module Imap
  # Moves one message to another folder on the server and mirrors the move in the local
  # index. The destination is a folder path, its readable name, or a special-use name
  # (Archive, Trash, ...). UID MOVE is used where the server has MOVE; otherwise the message
  # is copied, flagged \Deleted and removed with UID EXPUNGE, which touches nothing else.
  # A connection lost once the move was sent raises UncertainWrite: it may have happened.
  #
  # The result's id is the message's id after the move: the same row, re-keyed to the new UID,
  # or nil on Gmail when the destination already indexes the message (see #reindex).
  class MessageMover
    Result = Struct.new(:folder, :moved, :id, keyword_init: true)

    class FolderNotFound < StandardError; end
    class MessageGone < StandardError; end
    class CannotMoveSafely < StandardError; end

    # Names servers give a Trash folder that does not advertise \Trash, compared case-insensitively.
    TRASH_NAMES = ["Trash", "Deleted", "Deleted Messages", "Koš", "Papierkorb", "Corbeille"].freeze

    def self.call(message, to:)
      new(message, to:).call
    end

    # Moves to the Trash folder, found by special-use then by its usual names. Never creates one.
    def self.trash(message)
      new(message, to: "Trash", trash: true).call
    end

    def initialize(message, to:, trash: false)
      @message = message
      @destination = to.to_s.strip
      @trash = trash
    end

    def call
      account = message.mail_account
      UncertainWrite.guard do |write|
        Connection.open(account) do |imap|
          target = resolve(FolderLister.new(account).list(imap))
          source = message.mail_folder
          return Result.new(folder: target.name, moved: false, id: message.id) if target.name == source.name

          select_source(imap)
          write.sent!
          assigned = transfer(imap, target.name)
          reindex(target, assigned)
          Result.new(folder: target.name, moved: true, id: (message.id unless message.destroyed?))
        end
      end
    end

    private
      attr_reader :message, :destination

      def resolve(folders)
        selectable = folders.select(&:selectable)
        return find_trash(selectable) if @trash

        found = selectable.find { |folder| folder.name == destination } ||
          selectable.find { |folder| folder.special_use.to_s.casecmp?(destination) } ||
          selectable.find { |folder| Net::IMAP.decode_utf7(folder.name).casecmp?(destination) }
        found || raise(FolderNotFound, "No folder called #{destination.inspect}. Call list_folders for the folders of this mailbox.")
      end

      def find_trash(folders)
        folders.find { |folder| folder.special_use == :trash } ||
          folders.find { |folder| TRASH_NAMES.any? { |name| name.casecmp?(Net::IMAP.decode_utf7(folder.name.split(folder.delimiter.to_s.presence || "/").last)) } } ||
          raise(FolderNotFound, "This mailbox has no Trash folder, so the message was not deleted. Delete it in your mail client instead.")
      end

      def select_source(imap)
        imap.select(message.mail_folder.name)
        raise MessageGone unless imap.responses("UIDVALIDITY", &:last) == message.uidvalidity
        raise MessageGone if imap.uid_fetch(message.uid, "UID").blank?
      rescue Net::IMAP::NoResponseError, Net::IMAP::BadResponseError
        raise MessageGone
      end

      # Returns the UID the message got in the destination, or nil when the server does not say.
      def transfer(imap, target_name)
        capabilities = imap.capability
        if capabilities.include?("MOVE")
          response = imap.uid_move(message.uid, target_name)
        else
          raise CannotMoveSafely, "This server can neither MOVE nor UID EXPUNGE, so a message cannot be moved without risking others." unless capabilities.include?("UIDPLUS")

          response = imap.uid_copy(message.uid, target_name)
          imap.uid_store(message.uid, "+FLAGS.SILENT", [ :Deleted ])
          imap.uid_expunge(message.uid)
        end
        copy_uid(imap, response)
      end

      def copy_uid(imap, response)
        data = imap.responses("COPYUID", &:last) || response&.data&.code&.data
        return nil unless data.respond_to?(:assigned_uids)

        [ data.uidvalidity, data.assigned_uids.numbers.first ]
      end

      # With the new UID the row follows the message. Without it - the destination is not indexed
      # yet, its UIDVALIDITY changed or the server did not say - the row stays where it was and a
      # sync is queued: MessageSync sees the message vanish from the source and appear in the
      # destination, and re-keys this row, so its id stays valid.
      #
      # On Gmail folders are labels and one message has a row per label (see MessageSync): a move
      # out of a label only drops that label, a move to Trash removes every label, and a row
      # never lands where the message is already indexed (the destination holds it, or it goes
      # to All Mail while another label still does - All Mail only indexes unlabelled mail).
      def reindex(target, assigned)
        folder = message.mail_account.mail_folders.find_by(name: target.name)
        siblings = gmail_siblings
        if @trash
          siblings.delete_all
        elsif siblings.where(mail_folder: folder).exists? || (target.special_use == :all && siblings.exists?)
          return message.destroy!
        end
        if assigned && folder && folder.uidvalidity == assigned.first
          message.update!(mail_folder: folder, uid: assigned.last, uidvalidity: folder.uidvalidity)
        else
          MailAccountSyncJob.perform_later(message.mail_account)
        end
      end

      # The other index rows of the same Gmail message, none elsewhere.
      def gmail_siblings
        return MailMessage.none unless message.gm_msgid

        message.mail_account.mail_messages.where(gm_msgid: message.gm_msgid).where.not(id: message.id)
      end
  end
end
