# frozen_string_literal: true

module McpTools
  # Base for every mcp4mail tool. A tool is read-only unless it says otherwise with write_tool,
  # and McpToolRegistry refuses any tool that declares neither. A write tool runs only against
  # a mailbox whose owner switched on "Allow the AI to make changes" (MailAccount#writable).
  #
  # Every call is scoped to the signed-in user's own MailAccount records, counted against a
  # per-user quota that spans all of their connected clients (Hitch already limits each
  # user + client pair), and written to McpAuditEvent.
  class ApplicationTool < Hitch::MCP::Tool
    READ_ONLY_ANNOTATIONS = {
      read_only_hint: true,
      destructive_hint: false,
      idempotent_hint: true,
      open_world_hint: false
    }.freeze

    # What the model reads when it asks a read-only mailbox for a change: the one thing the
    # person has to do, not an error code.
    READ_ONLY_MAILBOX = "This mailbox is read-only. The owner can allow changes in mcp4mail under Mail accounts."

    # What a writable mailbox says when the owner left one group of changes off, per permission.
    PERMISSION_ACTIONS = {
      flags: "mark or flag messages",
      organize: "move messages or create folders",
      drafts: "write drafts",
      send: "send email",
      trash: "delete messages"
    }.freeze

    # Imap::ServiceLimited is not a Net::IMAP::Error, so it passes every tool's own rescue and
    # lands here: the mail server (Gmail, in practice) is limiting access, nothing is broken.
    SERVICE_LIMITED = "Gmail temporarily limited access to this mailbox (too many simultaneous connections, " \
      "or today's download limit is used up). Nothing is wrong with the mailbox; try again later."

    # What the model reads when the server dropped the connection after a write went out: the
    # change may be done, so retrying blindly could do it twice (or act on a stale id).
    UNCERTAIN_WRITE = "The mail server did not confirm this change in time, so it may already have happened. " \
      "Do not repeat it yet: check with search_messages or list_folders first. The index is being refreshed now."

    # What the model reads when an indexed message is no longer where the index says it is.
    MESSAGE_GONE = "This message is no longer on the server. Run search_messages again to get a fresh id."

    # A message id that is not in the mailbox the call named.
    NOT_IN_MAILBOX = "No message with that id in this mailbox."

    USER_CALLS =McpQuota.new("tool-calls", to: 240, within: 1.minute)

    class << self
      def inherited(subclass)
        super
        subclass.annotations(**READ_ONLY_ANNOTATIONS)
      end

      # A human name for the tool. MCP clients show it instead of the wire name, and so
      # does the activity list on the mailboxes page - a person reads "Search messages",
      # not search_messages. annotations replaces the whole hash, so merge into it.
      def title(value = nil)
        return (annotations || {})[:title] if value.nil?

        annotations(**(annotations || {}), title: value)
      end

      # One-line opt-out of the read-only defaults for a future write tool: `destructive true`
      # (or `destructive false` for a write that only adds, e.g. saving a draft). Either way
      # the tool is no longer read-only and not idempotent unless it says so afterwards.
      def destructive(value)
        annotations(**(annotations || {}), read_only_hint: false, destructive_hint: value, idempotent_hint: false)
      end

      def read_only?
        declared = annotations || {}
        declared[:read_only_hint] == true && declared[:destructive_hint] == false
      end

      # Declares a tool that changes the mailbox. Whether it can destroy anything is the
      # tool's own answer, so it has no default; the same goes for the AI permission group (a key
      # of MailAccount::AI_PERMISSIONS) the owner has to switch on for it. Annotations set before
      # this call (a title) are kept.
      def write_tool(destructive:, permission:)
        raise ArgumentError, "destructive: must be true or false" unless destructive == true || destructive == false
        raise ArgumentError, "permission: must be one of #{MailAccount::AI_PERMISSIONS.keys.inspect}" unless MailAccount::AI_PERMISSIONS.key?(permission)

        @write_tool = true
        @permission = permission
        annotations(**(annotations || {}), read_only_hint: false, destructive_hint: destructive, idempotent_hint: false)
      end

      attr_reader :permission

      def write_tool?
        @write_tool == true
      end

      def available_to?(context)
        context.principal.is_a?(User)
      end

      # An account id that is not the caller's is refused before any tool code runs.
      def authorize!(context, arguments:)
        return unless arguments.key?("account_id")
        return if context.principal.mail_accounts.exists?(id: arguments["account_id"])

        McpAuditEvent.record!(context:, tool_name:, outcome: "denied", error_code: "foreign_account", mail_account_id: arguments["account_id"])
        raise Hitch::MCP::Forbidden
      end

      def perform(context, arguments:)
        new(context, arguments).invoke
      end
    end

    attr_reader :context, :arguments

    def initialize(context, arguments)
      @context = context
      @arguments = arguments
      @rows_returned = 0
    end

    def invoke
      started_at = @started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      outcome = "error"

      if self.class.write_tool? && !mail_account.writable?
        outcome = "denied"
        return error_result(:read_only_mailbox, READ_ONLY_MAILBOX)
      end

      if self.class.write_tool? && !mail_account.allows?(self.class.permission)
        outcome = "denied"
        return error_result(:permission_off, permission_denied_message)
      end

      unless USER_CALLS.admit?(current_user)
        outcome = "rate_limited"
        return error_result(:rate_limited, "Rate limit exceeded; slow down and retry in a minute.")
      end

      result = call
      outcome = result.kind == :error ? "error" : "ok"
      result
    rescue McpSearchGuard::Exhausted => exhausted
      outcome = "search_limited"
      error_result(:search_limited, exhausted.message)
    rescue Imap::ServiceLimited
      error_result(:service_limited, SERVICE_LIMITED)
    rescue Imap::UncertainWrite => uncertain
      report_write_failure(uncertain)
      MailAccountSyncJob.perform_later(mail_account)
      error_result(:uncertain_write, UNCERTAIN_WRITE)
    rescue StandardError
      # Hitch turns it into the generic tool error and reports it; the audit says it was one.
      @error_code = "exception"
      raise
    ensure
      mail_account_id = @mail_account&.id || arguments["account_id"]
      McpAuditEvent.record!(
        context:,
        tool_name: self.class.tool_name,
        outcome:,
        error_code: outcome == "ok" ? nil : (@error_code || "unclassified"),
        mail_account_id:,
        rows_returned: @rows_returned,
        duration_ms: ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at) * 1000).round
      )
      record_sighting(mail_account_id) if mail_account_id
    end

    private
      def permission_denied_message
        "This mailbox does not let the AI #{PERMISSION_ACTIONS.fetch(self.class.permission)}. " \
          "The owner can allow it in mcp4mail under Mail accounts."
      end

      # Every error a tool returns goes through here, so its audit event says which failure it was
      # (a code of McpAuditEvent::ERROR_CODES). One returned without it is audited as unclassified.
      def error_result(code, message)
        @error_code = code.to_s
        Hitch::MCP::Result.error(message)
      end

      # A message id that is none of the caller's messages. An id lives as long as its index row:
      # a message moved or deleted in a mail client is indexed again under a new id, or not at
      # all, so retrying the same id never helps.
      def message_not_found(id)
        "No message with id #{id} in your mailboxes. A message moved or deleted in a mail client " \
          "gets a new id or is gone: run search_messages again for current ids rather than retrying this one."
      end

      # A tool's answer to a connection that failed before anything was sent. A write tool that
      # timed out is also reported, so the operator sees how often a server (Gmail) is too slow.
      def unreachable(error)
        report_write_failure(error) if self.class.write_tool? && error.is_a?(Timeout::Error)
        error_result(:mail_server_unreachable, "Could not reach the mail server (#{error.message}). Try again.")
      end

      def report_write_failure(error)
        elapsed_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - @started_at) * 1000).round
        data = { tool: self.class.tool_name, mail_account_id: mail_account.id, host: mail_account.host, elapsed_ms: }
        Rails.logger.warn("[#{self.class.name}] write failed #{data.to_json}: #{error.class}: #{error.message}")
        ExceptionNotifier.notify_exception(error, data:)
      end

      def call
        raise NotImplementedError, "#{self.class.name} must implement #call"
      end

      def current_user
        context.principal
      end

      # authorize! has already proven the account is the caller's. The alert is a side effect
      # of the call, so a failure here is reported and never turns into a failed tool call.
      def record_sighting(mail_account_id)
        Rails.error.handle(ActiveRecord::ActiveRecordError) do
          McpClientSighting.record!(context:, mail_account_id:)
        end
      end

      def mail_accounts
        current_user.mail_accounts
      end

      # authorize! has already proven the id is the caller's; find stays scoped regardless.
      # A write tool whose account comes from something else (a message id) overrides this,
      # because the writable check before #call asks it which mailbox is about to change.
      def mail_account
        @mail_account ||= mail_accounts.find(arguments.fetch("account_id"))
      end

      def search_guard
        @search_guard ||= McpSearchGuard.new(mail_account)
      end

      def rows_returned!(count)
        @rows_returned = count
      end

      def json_result(value)
        text = JSON.generate(value)
        Hitch::MCP::Result.structured(JSON.parse(text), text:)
      end

      def account_summary(account)
        account.slice(:id, :display_name, :host, :port, :ssl, :username, :default_folder, :writable)
          .merge(ai_permissions: account.ai_permissions)
          .merge(index_freshness(account))
      end

      # How old the account's mail index is: the oldest folder sync, so one folder that stopped
      # syncing is not hidden behind the rest. Folders are read once (preloaded by the list tool).
      def index_freshness(account)
        folders = account.mail_folders.to_a
        freshness = { indexed_at: folders.filter_map(&:last_synced_at).min&.iso8601 }
        errors = folders.select { |folder| folder.last_error.present? }
        freshness[:sync_errors] = errors.map { |folder| { folder: folder.name, error: folder.last_error } } if errors.any?
        freshness
      end
  end
end
