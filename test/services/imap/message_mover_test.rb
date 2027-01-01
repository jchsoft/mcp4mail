require "test_helper"

class Imap::MessageMoverTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @mailboxes = {
      "INBOX" => { uidvalidity: 111, messages: [ { uid: 1, flags: [] }, { uid: 2, flags: [] } ] },
      "Archive" => { uidvalidity: 222, messages: [] },
      "Trash" => { uidvalidity: 333, messages: [] }
    }
  end

  teardown { @server&.stop }

  def start_server(capabilities: "IMAP4rev1 UIDPLUS MOVE", delimiter: "/", delays: {})
    @server = FakeImapServer.new(
      capabilities:, mailboxes: @mailboxes, delimiter:, delays:,
      folders: [ { name: "INBOX" }, { name: "Archive", attrs: %w[Archive] }, { name: "Trash", attrs: %w[Trash] } ]
    ).start
    @account = users(:one).mail_accounts.create!(host: "127.0.0.1", port: @server.port, ssl: false, username: "bob", password: "fixture-app-password", writable: true)
    @inbox = @account.mail_folders.create!(name: "INBOX", uidvalidity: 111)
    @archive = @account.mail_folders.create!(name: "Archive", uidvalidity: 222)
  end

  def build_message(uid: 1, uidvalidity: 111)
    @account.mail_messages.create!(mail_folder: @inbox, uid:, uidvalidity:)
  end

  test "moves with UID MOVE and re-keys the local row to the new UID" do
    start_server
    row = build_message

    result = Imap::MessageMover.call(row, to: "Archive")

    assert result.moved
    assert_equal row.id, result.id
    assert_equal [ 1 ], @mailboxes["Archive"][:messages].map { |m| m[:uid] }
    assert_equal [ 2 ], @mailboxes["INBOX"][:messages].map { |m| m[:uid] }
    assert_equal [ @archive, 1, 222 ], row.reload.then { |r| [ r.mail_folder, r.uid, r.uidvalidity ] }
  end

  test "a slow login does not eat the time a slow move needs" do
    start_server(delays: { login: 1.2, move: 1.2 })
    row = build_message

    # Together they take longer than either budget, so this needs one budget per phase.
    result = stub_const(Imap::Connection, :LOGIN_TIMEOUT, 2) { stub_const(Imap::Connection, :TIMEOUT, 2) { Imap::MessageMover.call(row, to: "Archive") } }

    assert result.moved
    assert_equal @archive, row.reload.mail_folder
  end

  test "a timeout after the move went out raises UncertainWrite, and the server did move it" do
    start_server(delays: { move: 2 })
    row = build_message

    error = stub_const(Imap::Connection, :TIMEOUT, 0.5) do
      assert_raises(Imap::UncertainWrite) { Imap::MessageMover.call(row, to: "Archive") }
    end

    assert_kind_of Timeout::Error, error.cause
    assert_equal [ 1 ], @mailboxes["Archive"][:messages].map { |m| m[:uid] }
    assert_equal @inbox, row.reload.mail_folder
  end

  test "a timeout before the move went out is a plain timeout" do
    start_server(delays: { login: 2 })
    row = build_message

    stub_const(Imap::Connection, :LOGIN_TIMEOUT, 0.5) do
      assert_raises(Timeout::Error) { Imap::MessageMover.call(row, to: "Archive") }
    end
    assert_empty @mailboxes["Archive"][:messages]
  end

  test "finds the destination by special-use name or readable name, case-insensitively" do
    start_server

    assert_equal "Archive", Imap::MessageMover.call(build_message, to: "archive").folder
    assert_equal "Trash", Imap::MessageMover.call(build_message(uid: 2), to: "TRASH").folder
  end

  test "moving to the folder it is already in does nothing" do
    start_server

    row = build_message
    result = Imap::MessageMover.call(row, to: "INBOX")

    assert_not result.moved
    assert_equal row.id, result.id
    assert_equal 2, @mailboxes["INBOX"][:messages].size
  end

  test "keeps the row and queues a sync when the destination folder is not indexed yet; the sync re-keys it" do
    @mailboxes["INBOX"][:messages].first[:envelope] = { message_id: "<moved@example.com>" }
    start_server
    @archive.destroy!
    @inbox.update!(last_synced_uid: 2, last_synced_at: 1.hour.ago)
    row = @account.mail_messages.create!(mail_folder: @inbox, uid: 1, uidvalidity: 111, message_id: "<moved@example.com>")

    result = nil
    assert_enqueued_with(job: MailAccountSyncJob, args: [ @account ]) { result = Imap::MessageMover.call(row, to: "Archive") }
    assert_equal row.id, result.id
    assert_equal 1, @mailboxes["Archive"][:messages].size

    Imap::MessageSync.call(@account)

    assert_equal [ "Archive", 1 ], row.reload.then { |r| [ r.mail_folder.name, r.uid ] }
    assert_equal 1, @account.mail_messages.where(message_id: "<moved@example.com>").count
  end

  test "keeps the row and queues a sync when the destination UIDVALIDITY differs from the indexed one" do
    start_server
    @archive.update!(uidvalidity: 999)
    row = build_message

    assert_enqueued_with(job: MailAccountSyncJob, args: [ @account ]) { Imap::MessageMover.call(row, to: "Archive") }

    assert_equal [ @inbox, 1 ], row.reload.then { |r| [ r.mail_folder, r.uid ] }
  end

  test "without MOVE it copies, flags \\Deleted and expunges just that UID" do
    start_server(capabilities: "IMAP4rev1 UIDPLUS")
    row = build_message

    Imap::MessageMover.call(row, to: "Archive")

    assert_equal [ 2 ], @mailboxes["INBOX"][:messages].map { |m| m[:uid] }
    assert_equal 1, @mailboxes["Archive"][:messages].size
    assert_equal "Archive", row.reload.mail_folder.name
  end

  test "refuses to move when the server has neither MOVE nor UIDPLUS" do
    start_server(capabilities: "IMAP4rev1")

    assert_raises(Imap::MessageMover::CannotMoveSafely) { Imap::MessageMover.call(build_message, to: "Archive") }
    assert_equal 2, @mailboxes["INBOX"][:messages].size
  end

  test "raises FolderNotFound for an unknown destination" do
    start_server

    assert_raises(Imap::MessageMover::FolderNotFound) { Imap::MessageMover.call(build_message, to: "Nowhere") }
  end

  test "raises MessageGone when the UIDVALIDITY has changed" do
    start_server

    assert_raises(Imap::MessageMover::MessageGone) { Imap::MessageMover.call(build_message(uidvalidity: 999), to: "Archive") }
  end

  test "raises MessageGone when the uid is no longer on the server" do
    start_server

    assert_raises(Imap::MessageMover::MessageGone) { Imap::MessageMover.call(build_message(uid: 404), to: "Archive") }
  end

  test "raises MessageGone when the source folder is gone" do
    start_server
    @mailboxes.delete("INBOX")

    assert_raises(Imap::MessageMover::MessageGone) { Imap::MessageMover.call(build_message, to: "Archive") }
  end

  test "trash moves to the Trash folder found by special-use" do
    start_server

    result = Imap::MessageMover.trash(build_message)

    assert_equal "Trash", result.folder
    assert_equal 1, @mailboxes["Trash"][:messages].size
  end

  test "trash finds a folder by its usual name, including under a parent" do
    @mailboxes["INBOX/Papierkorb"] = { uidvalidity: 444, messages: [] }
    @mailboxes.delete("Trash")
    start_server
    @server.instance_variable_get(:@folders).replace([ { name: "INBOX" }, { name: "INBOX/Papierkorb" } ])

    assert_equal "INBOX/Papierkorb", Imap::MessageMover.trash(build_message).folder
  end

  # Czech providers such as Seznam may name Trash in Czech, sent as modified UTF-7, with no \Trash.
  test "trash finds a Czech Koš folder sent in modified UTF-7 without special-use" do
    kos = Net::IMAP.encode_utf7("Koš")
    @mailboxes[kos] = { uidvalidity: 555, messages: [] }
    @mailboxes.delete("Trash")
    start_server(capabilities: "IMAP4rev1 UIDPLUS")
    @server.instance_variable_get(:@folders).replace([ { name: "INBOX" }, { name: kos } ])

    assert_equal kos, Imap::MessageMover.trash(build_message).folder
    assert_equal 1, @mailboxes[kos][:messages].size
    assert_equal 1, @mailboxes["INBOX"][:messages].size
  end

  # iCloud names Trash "Deleted Messages"; it may be sent without \Trash.
  test "trash finds an iCloud Deleted Messages folder without special-use" do
    @mailboxes["Deleted Messages"] = { uidvalidity: 556, messages: [] }
    @mailboxes.delete("Trash")
    start_server(capabilities: "IMAP4rev1 UIDPLUS")
    @server.instance_variable_get(:@folders).replace([ { name: "INBOX" }, { name: "Deleted Messages" } ])

    assert_equal "Deleted Messages", Imap::MessageMover.trash(build_message).folder
    assert_equal 1, @mailboxes["Deleted Messages"][:messages].size
  end

  # Fastmail (Cyrus) advertises MOVE and SPECIAL-USE; Trash is flagged \Trash, and a "Junk Mail"
  # folder sits beside it that must never be mistaken for Trash.
  test "trash uses the special-use Trash folder on a Fastmail-style layout" do
    start_server(capabilities: "IMAP4rev1 UIDPLUS MOVE SPECIAL-USE CONDSTORE")
    @mailboxes["Junk Mail"] = { uidvalidity: 444, messages: [] }
    @server.instance_variable_get(:@folders).replace([
      { name: "INBOX" }, { name: "Archive", attrs: %w[Archive] },
      { name: "Junk Mail", attrs: %w[Junk] }, { name: "Trash", attrs: %w[Trash] }
    ])

    assert_equal "Trash", Imap::MessageMover.trash(build_message).folder
    assert_equal 1, @mailboxes["Trash"][:messages].size
    assert_empty @mailboxes["Junk Mail"][:messages]
  end

  # Courier-IMAP: every folder under "INBOX." with a dot separator, no SPECIAL-USE and no MOVE, so Trash
  # is found by name and the move falls back to copy + \\Deleted + expunge.
  test "trash finds an INBOX.Trash folder on a Courier-style server without special-use or MOVE" do
    @mailboxes["INBOX.Trash"] = { uidvalidity: 444, messages: [] }
    @mailboxes.delete("Trash")
    start_server(capabilities: "IMAP4rev1 UIDPLUS", delimiter: ".")
    @server.instance_variable_get(:@folders).replace([ { name: "INBOX" }, { name: "INBOX.Sent" }, { name: "INBOX.Trash" } ])

    assert_equal "INBOX.Trash", Imap::MessageMover.trash(build_message).folder
    assert_equal 1, @mailboxes["INBOX.Trash"][:messages].size
    assert_equal [ 2 ], @mailboxes["INBOX"][:messages].map { |m| m[:uid] }
  end

  # Zoho names its system folders in plain English; Trash must be found by name if \Trash is not sent.
  test "trash finds a Zoho Trash folder without special-use" do
    start_server(capabilities: "IMAP4rev1 UIDPLUS")
    @server.instance_variable_get(:@folders).replace([ { name: "Inbox" }, { name: "Sent" }, { name: "Spam" }, { name: "Trash" } ])

    assert_equal "Trash", Imap::MessageMover.trash(build_message).folder
    assert_equal 1, @mailboxes["Trash"][:messages].size
  end

  test "trash raises FolderNotFound and moves nothing when there is no Trash folder" do
    @mailboxes.delete("Trash")
    start_server
    @server.instance_variable_get(:@folders).reject! { |f| f[:name] == "Trash" }

    assert_raises(Imap::MessageMover::FolderNotFound) { Imap::MessageMover.trash(build_message) }
    assert_equal 2, @mailboxes["INBOX"][:messages].size
  end
end
