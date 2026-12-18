require "test_helper"

# The audit says why a tool call failed only if every error goes through error_result with a
# code the audit accepts. Read from the source, so a branch no other test reaches is held to it too.
class McpTools::ErrorCodesTest < ActiveSupport::TestCase
  TOOL_FILES = Rails.root.glob("app/tools/mcp_tools/*.rb")

  test "every code a tool passes to error_result is one McpAuditEvent accepts" do
    used = TOOL_FILES.flat_map { |path| path.read.scan(/error_result\(:(\w+)/).flatten }.uniq

    assert_operator used.size, :>, 10
    assert_empty used - McpAuditEvent::ERROR_CODES
  end

  test "no tool returns an error around error_result" do
    direct = TOOL_FILES.reject { |path| path.basename.to_s == "application_tool.rb" }
      .select { |path| path.read.include?("Result.error") }

    assert_empty direct.map { |path| path.basename.to_s }
  end
end
