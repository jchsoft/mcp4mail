module Imap
  # Imports message headers from every folder of a MailAccount into mail_messages, so that
  # searching happens in Postgres and never through IMAP SEARCH at query time.
  #
  # Each folder is synced incrementally by UID: only messages above the folder's
  # last_synced_uid are fetched, in batches, and the cursor is committed together with each
  # batch. A crash mid-folder therefore resumes from the last committed batch instead of
  # starting over. The UIDVALIDITY reported on EXAMINE is checked on every run; when the
  # server has changed it, the stored UIDs no longer identify the same messages and the
  # folder is imported again from zero.
  #
  # Gmail (X-GM-EXT-1) needs one exception, or every message would be indexed two or three
  # times: labels are folders, "[Gmail]/All Mail" holds every message again, and Important and
  # Starred are views of messages that live elsewhere. The virtual views are not synced at all.
  # All Mail is synced last and keeps only the messages no other folder has indexed - matched by
  # X-GM-MSGID, the id Gmail gives every copy of one message - so archived mail, which sits in
  # All Mail alone, stays searchable. When an archived message gets a label again, the labelled
  # copy replaces its All Mail row. A message under several labels (INBOX and Work) keeps one row
  # per label, so searching a folder still finds it. Skipping All Mail outright would lose
  # archived mail; collapsing every label into one row would break folder search.
  # Servers without X-GM-EXT-1 (e.g. Dovecot's virtual \All) are synced folder by folder as before.
  #
  # A message the owner moves in their own mail client vanishes from one folder and turns up in
  # another under a new UID. Its row keeps its id, because an AI may still hold that id from an
  # earlier search. Rows whose UID vanished are not deleted on the spot but collected for the
  # whole run; at the end each is matched with a row indexed since its folder was last seen
  # intact - by X-GM-MSGID on Gmail, by Message-ID elsewhere, size and INTERNALDATE breaking
  # ties - and takes over that row's place. Only a vanished row with no such match is deleted:
  # the message is really gone. Folders are synced one after another, so the source folder may
  # be refreshed before or after the destination imports the message; collecting first and
  # matching last works in either order.
  class MessageSync
    BATCH_SIZE = 200

    # Gmail views whose messages are always in another synced folder too.
    GMAIL_VIRTUAL = %i[important flagged].freeze

    # A first import of a large mailbox takes far longer than Connection's default timeout.
    # If it is hit anyway, the job is retried and continues from the committed cursors.
    TIMEOUT = 10.minutes.to_i

    # A server that does not report UIDVALIDITY gives no way to tell whether stored UIDs still
    # point at the same messages, so such a folder is not indexed at all.
    class MissingUidvalidity < StandardError; end

    Result = Struct.new(:folders_synced, :messages_imported, :folders_reset, :folders_failed, keyword_init: true)

    def self.call(mail_account, batch_size: BATCH_SIZE, timeout: TIMEOUT)
      new(mail_account, batch_size: batch_size, timeout: timeout).call
    end

    def initialize(mail_account, batch_size: BATCH_SIZE, timeout: TIMEOUT)
      @mail_account = mail_account
      @batch_size = batch_size
      @timeout = timeout
      @result = Result.new(folders_synced: 0, messages_imported: 0, folders_reset: [], folders_failed: [])
    end

    def call
      @started_at = Time.current
      @vanished = {}
      Connection.open(mail_account, timeout: timeout) do |imap|
        @gmail = imap.capability.include?("X-GM-EXT-1")
        folders_to_sync(FolderLister.new(mail_account).list(imap)).each do |remote_folder|
          sync_folder(imap, remote_folder)
        end
      end
      result
    ensure
      adopt_moved_messages
    end

    private

    attr_reader :mail_account, :batch_size, :timeout, :result, :gmail

    def folders_to_sync(remote_folders)
      selectable = remote_folders.select(&:selectable)
      return selectable unless gmail

      all_mail, labels = selectable.reject { |folder| GMAIL_VIRTUAL.include?(folder.special_use) }
                                   .partition { |folder| folder.special_use == :all }
      labels + all_mail
    end

    def sync_folder(imap, remote_folder)
      folder = mail_account.mail_folders.find_or_create_by!(name: remote_folder.name)
      folder.update!(delimiter: remote_folder.delimiter, special_use: remote_folder.special_use&.to_s)

      imap.examine(folder.name)
      check_uidvalidity(folder, imap.responses("UIDVALIDITY", &:last))
      indexed_up_to = folder.last_synced_uid
      import_new_messages(imap, folder, imap.responses("UIDNEXT", &:last))
      refresh_indexed_messages(imap, folder, indexed_up_to)

      folder.update!(last_synced_at: Time.current, last_error: nil)
      result.folders_synced += 1
    rescue Net::IMAP::NoResponseError, Net::IMAP::BadResponseError, MissingUidvalidity => e
      # A usage limit refuses every folder alike, so it ends the whole sync.
      raise if ServiceLimited.limit?(e)

      # The folder is gone or cannot be opened; the other folders are still worth syncing.
      folder&.update_columns(last_error: e.message)
      result.folders_failed << remote_folder.name
    end

    def check_uidvalidity(folder, uidvalidity)
      raise MissingUidvalidity, "#{folder.name}: server reported no UIDVALIDITY" if uidvalidity.nil?
      return unless folder.adopt_uidvalidity!(uidvalidity)

      Rails.logger.warn(
        "[Imap::MessageSync] mail_account_id=#{mail_account.id} folder=#{folder.name.inspect} " \
        "UIDVALIDITY changed to #{uidvalidity}; re-importing the folder"
      )
      result.folders_reset << folder.name
    end

    def import_new_messages(imap, folder, uidnext)
      from_uid = folder.last_synced_uid + 1
      return if uidnext && from_uid >= uidnext

      # "n:*" also matches the highest UID when that is below n, hence the filter.
      uids = imap.uid_search([ "UID", Net::IMAP::SequenceSet.new(from_uid..) ]).select { |uid| uid >= from_uid }.sort

      uids.each_slice(batch_size) do |batch|
        rows = Array(imap.uid_fetch(batch, fetch_attrs)).filter_map { |data| row_for(folder, data) }
        store_batch(folder, rows, batch.last)
      end
    end

    # Mail read, flagged or deleted in the owner's own client after it was indexed: re-read FLAGS of
    # every message indexed before this run and follow the changes. Rows the server no longer has are
    # set aside for #adopt_moved_messages, which tells a moved message from a deleted one.
    # Messages imported by this run are skipped, their flags are fresh. A Gmail message under several
    # labels is refreshed through each label's own folder, so all its copies end up with the same flags.
    def refresh_indexed_messages(imap, folder, up_to_uid)
      stored = folder.mail_messages.where(uidvalidity: folder.uidvalidity, uid: ..up_to_uid).order(:uid).pluck(:uid, :flags).to_h
      stored.keys.each_slice(batch_size) do |batch|
        current = Array(imap.uid_fetch(batch, "FLAGS")).to_h { |data| [ data.uid, Array(data.flags).map(&:to_s) ] }
        gone = batch - current.keys
        set_aside(folder.mail_messages.where(uidvalidity: folder.uidvalidity, uid: gone), since: folder.last_synced_at) if gone.any?
        current.reject { |uid, flags| stored[uid] == flags }.group_by { |_, flags| flags }.each do |flags, changed|
          folder.mail_messages.where(uidvalidity: folder.uidvalidity, uid: changed.map(&:first)).update_all(flags: flags)
        end
      end
    end

    # Rows of messages that left their folder. Each remembers since when the message may have
    # turned up elsewhere: the last time its folder was seen with it, or the start of this run.
    def set_aside(rows, since:)
      rows.pluck(:id).each { |id| @vanished[id] ||= since || @started_at }
    end

    # A vanished row takes over the place of the row its message got in another folder, so its id
    # stays valid, and that newer row is dropped. A vanished row without a successor is deleted.
    def adopt_moved_messages
      return if @vanished.blank?

      MailMessage.where(id: @vanished.keys).order(:id).each do |row|
        MailMessage.transaction do
          successor = successor_of(row)
          if successor
            successor.delete
            row.update_columns(successor.attributes.except("id", "created_at"))
          else
            row.delete
          end
        end
      end
      @vanished = {}
    end

    # The row indexed since the vanished row's folder was last seen with it that holds the same
    # message, preferring one of the same size and INTERNALDATE. A copy indexed before that keeps
    # its own row and id: only mail that turned up after the folder was last seen counts as moved.
    def successor_of(row)
      key = if row.gm_msgid then { gm_msgid: row.gm_msgid }
      elsif row.message_id.present? then { message_id: row.message_id }
      end
      return nil unless key

      candidates = mail_account.mail_messages.where(key).where.not(id: @vanished.keys).where(created_at: @vanished[row.id]..)
      candidates.min_by { |candidate| [ -[ candidate.size == row.size, candidate.internal_date == row.internal_date ].count(true), candidate.id ] }
    end

    def fetch_attrs
      gmail ? MessageHeaders::FETCH_ATTRS + [ "X-GM-MSGID" ] : MessageHeaders::FETCH_ATTRS
    end

    def row_for(folder, fetch_data)
      return nil if fetch_data.uid.nil?

      MessageHeaders.attributes(fetch_data).merge(
        mail_account_id: mail_account.id,
        mail_folder_id: folder.id,
        uidvalidity: folder.uidvalidity,
        gm_msgid: gmail ? fetch_data.attr["X-GM-MSGID"] : nil
      )
    end

    # Rows and cursor are committed together, so the cursor never runs ahead of the index.
    # Timestamps come from the app clock, not the transaction's, so #successor_of can compare
    # created_at with a folder's last_synced_at.
    def store_batch(folder, rows, last_uid)
      now = Time.current
      rows = rows.map { |row| row.merge(created_at: now, updated_at: now) }
      MailFolder.transaction do
        rows = dedupe_gmail(folder, rows) if gmail
        if rows.any?
          MailMessage.upsert_all(
            rows,
            unique_by: %i[mail_folder_id uidvalidity uid],
            update_only: rows.first.keys - %i[mail_account_id mail_folder_id uidvalidity uid created_at updated_at]
          )
        end
        folder.update!(last_synced_uid: last_uid)
      end
      result.messages_imported += rows.size
    end

    # All Mail keeps only what no other folder holds; any other folder takes over the All Mail
    # row of a message it now holds, which keeps its id (see #adopt_moved_messages). See the class comment.
    def dedupe_gmail(folder, rows)
      gm_msgids = rows.filter_map { |row| row[:gm_msgid] }
      return rows if gm_msgids.empty?

      if folder.special_use == "all"
        indexed = mail_account.mail_messages.where(gm_msgid: gm_msgids).where.not(mail_folder_id: folder.id).where.not(id: @vanished.keys)
                              .distinct.pluck(:gm_msgid).to_set
        rows.reject { |row| indexed.include?(row[:gm_msgid]) }
      else
        all_mail = mail_account.mail_folders.where(special_use: "all").select(:id)
        set_aside(mail_account.mail_messages.where(mail_folder_id: all_mail, gm_msgid: gm_msgids), since: @started_at)
        rows
      end
    end
  end
end
