require "test_helper"
require "hitch/mcp/test_helper"

# A tool that returns an error without saying why is a gap in that tool. The audit still records
# the call as failed, as unclassified, so the gap can be counted instead of hiding among the rest.
class McpAuditErrorCodeTest < ActionDispatch::IntegrationTest
  include Hitch::MCP::TestHelper

  class Uncoded < McpTools::ApplicationTool
    tool_name "uncoded"
    title "Uncoded"
    description "Test-only tool that fails without an error code."
    input_schema(type: "object", properties: {}, additionalProperties: false)

    private
      def call
        Hitch::MCP::Result.error("Something went wrong.")
      end
  end

  class Registry < McpToolRegistry
    register Uncoded, scopes: [ "mcp" ]
  end

  setup do
    McpQuota.store_override = ActiveSupport::Cache::MemoryStore.new
    @registry = Hitch.configuration.mcp.registry
    Hitch.configuration.mcp.registry = Registry.name
    @token = mint_mcp_token(principal: users(:one))
  end

  teardown do
    Hitch.configuration.mcp.registry = @registry
    McpQuota.store_override = nil
  end

  test "an error returned without a code is audited as unclassified" do
    post_mcp(method: "tools/call", token: @token, params: { name: "uncoded", arguments: {} })

    assert_response :success
    assert response.parsed_body.dig("result", "isError")
    assert_equal [ "uncoded", "error", "unclassified" ], McpAuditEvent.sole.values_at(:tool_name, :outcome, :error_code)
  end
end
