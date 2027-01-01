require "net/imap"
require "timeout"

module Imap
  # Opens an IMAP session for a MailAccount and guarantees it is closed again, even on
  # exception. Every attempt updates the account's last_connected_at / last_error, since
  # that bookkeeping matters no matter which service (folder listing, connection test, ...)
  # triggered the connection. An account that is not saved yet (the pre-save test on the
  # "add mailbox" form) has nowhere to record it, so it is skipped.
  class Connection
    # net-imap's own open_timeout only bounds the TCP connect + TLS handshake, not LOGIN
    # or any later command, so a server that stops responding after that would otherwise
    # hang the caller (e.g. a web worker) indefinitely. Each phase has its own budget:
    # Gmail alone can spend 6 s on connect + LOGIN, and that must not eat the time the
    # commands after it need. The worst case for a web request is the sum of the three.
    LOGIN_TIMEOUT = 10
    TIMEOUT = 15
    LOGOUT_TIMEOUT = 2

    def self.open(mail_account, timeout: TIMEOUT, &block)
      new(mail_account, timeout: timeout).open(&block)
    end

    def initialize(mail_account, timeout: TIMEOUT)
      @mail_account = mail_account
      @timeout = timeout
    end

    def open
      imap = nil

      Timeout.timeout(LOGIN_TIMEOUT) do
        imap = MailHost.imap(
          mail_account.host,
          port: mail_account.port,
          ssl: mail_account.ssl,
          open_timeout: LOGIN_TIMEOUT
        )
        imap.starttls if mail_account.starttls
        imap.login(mail_account.username, mail_account.password)
        log_capabilities(imap)
      end
      result = Timeout.timeout(timeout) { yield imap }

      record_success
      result
    rescue MailAccount::InternalHostRefused => e
      record_failure(e)
      MailHost.report(e, user_id: mail_account.user_id) if mail_account.persisted?
      raise
    rescue StandardError => e
      record_failure(e)
      limited = ServiceLimited.from(e)
      raise limited if limited

      raise
    ensure
      close(imap)
    end

    private

    attr_reader :mail_account, :timeout

    # The work is done (or failed) by now, so LOGOUT is a courtesy: a server that stalls on
    # it is cut off after LOGOUT_TIMEOUT instead of holding the caller's thread.
    def close(imap)
      return unless imap

      begin
        Timeout.timeout(LOGOUT_TIMEOUT) { imap.logout }
      rescue StandardError
        nil
      ensure
        imap.disconnect unless imap.disconnected?
      end
    end

    def log_capabilities(imap)
      Rails.logger.info(
        "[Imap::Connection] mail_account_id=#{mail_account.id} host=#{mail_account.host} " \
        "capabilities=#{imap.capability.join(', ')}"
      )
    end

    def record_success
      return unless mail_account.persisted?

      mail_account.update_columns(last_connected_at: Time.current, last_error: nil)
    end

    def record_failure(error)
      return unless mail_account.persisted?

      mail_account.update_columns(last_error: error.message)
    end
  end
end
