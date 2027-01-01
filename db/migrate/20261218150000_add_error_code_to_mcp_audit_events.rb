# Why a tool call failed, as a short code (message_not_found, mail_server_unreachable, ...).
# outcome only says that it failed, and one tool can fail in several ways. Empty when it succeeded.
class AddErrorCodeToMcpAuditEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :mcp_audit_events, :error_code, :string
  end
end
