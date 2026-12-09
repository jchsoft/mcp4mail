require "test_helper"
require "net/imap"

class Imap::ConnectionTest < ActiveSupport::TestCase
  include FakeMailHost

  def build_account(port:, ssl: false, password: "fixture-app-password")
    users(:one).mail_accounts.create!(
      host: "127.0.0.1", port: port, ssl: ssl,
      username: "bob", password: password, display_name: "Fake"
    )
  end

  test "yields a logged-in IMAP client and records last_connected_at" do
    server = FakeImapServer.new.start
    account = build_account(port: server.port)

    yielded = nil
    result = Imap::Connection.open(account) { |imap| yielded = imap }

    assert_kind_of Net::IMAP, yielded
    assert_equal yielded, result
    assert account.reload.last_connected_at.present?
    assert_nil account.last_error
  ensure
    server&.stop
  end

  test "closes the connection even when the block raises" do
    server = FakeImapServer.new.start
    account = build_account(port: server.port)

    assert_raises(RuntimeError) do
      Imap::Connection.open(account) { |_imap| raise "boom" }
    end

    assert_equal "boom", account.reload.last_error
  ensure
    server&.stop
  end

  test "records the login failure as last_error without touching last_connected_at" do
    server = FakeImapServer.new(login_ok: false).start
    account = build_account(port: server.port)

    assert_raises(Net::IMAP::NoResponseError) do
      Imap::Connection.open(account) { |imap| imap }
    end

    account.reload
    assert_nil account.last_connected_at
    assert_match(/LOGIN failed/, account.last_error)
  ensure
    server&.stop
  end

  test "raises a socket error for an unreachable host and records last_error" do
    server = FakeImapServer.new.start
    port = server.port
    server.stop

    account = build_account(port: port)

    # On macOS 27 a refused connect made with a connect timeout (net-imap's Socket.tcp)
    # reports success, and the refusal surfaces as EINVAL from the setsockopt right after.
    assert_raises(Errno::ECONNREFUSED, Errno::EINVAL) do
      Imap::Connection.open(account) { |imap| imap }
    end

    assert account.reload.last_error.present?
  end

  test "raises an SSL error when TLS is requested against a plaintext endpoint" do
    server = FakeImapServer.tls_trap
    account = build_account(port: server.port, ssl: true)

    assert_raises(OpenSSL::SSL::SSLError) do
      Imap::Connection.open(account) { |imap| imap }
    end
  ensure
    server&.stop
  end

  test "LOGIN has its own budget, so a slow login leaves the commands their whole timeout" do
    server = FakeImapServer.new(delays: { login: 0.6 }).start
    account = build_account(port: server.port)

    result = stub_const(Imap::Connection, :LOGIN_TIMEOUT, 1) do
      stub_const(Imap::Connection, :TIMEOUT, 0.5) { Imap::Connection.open(account) { |imap| sleep 0.3; imap.capability } }
    end

    assert_includes result, "IMAP4REV1"
  ensure
    server&.stop
  end

  test "a login that stalls past LOGIN_TIMEOUT raises Timeout::Error and records it" do
    server = FakeImapServer.new(delays: { login: 2 }).start
    account = build_account(port: server.port)

    stub_const(Imap::Connection, :LOGIN_TIMEOUT, 0.3) do
      assert_raises(Timeout::Error) { Imap::Connection.open(account) { flunk } }
    end
    assert account.reload.last_error.present?
  ensure
    server&.stop
  end

  test "a stalled LOGOUT is cut off and does not extend the call" do
    server = FakeImapServer.new(delays: { logout: 5 }).start
    account = build_account(port: server.port)

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    result = stub_const(Imap::Connection, :LOGOUT_TIMEOUT, 0.2) { Imap::Connection.open(account) { :done } }
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started

    assert_equal :done, result
    assert_operator elapsed, :<, 2
    assert account.reload.last_connected_at.present?
  ensure
    server&.stop
  end

  test "refuses a saved mailbox on an internal host, records it and reports it" do
    account = users(:one).mail_accounts.create!(host: "10.0.0.5", port: 993, username: "bob", password: "app-password", display_name: "Fake")
    reports = nil

    sockets = opened_sockets do
      reports = refusal_reports do
        private_hosts_refused { assert_raises(MailAccount::InternalHostRefused) { Imap::Connection.open(account) { flunk } } }
      end
    end

    assert_empty sockets
    assert_match(/inside the network/, account.reload.last_error)
    assert_equal({ user_id: account.user_id, host: "10.0.0.5", address: "10.0.0.5", port: 993, remote_ip: nil, user_agent: nil }, reports.sole.last)
  end
end
