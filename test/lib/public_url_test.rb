require "test_helper"
require Rails.root.join("config/public_url").to_s

# Production builds the links in emails and attachment downloads from HITCH_RESOURCE_URI.
class PublicUrlTest < ActiveSupport::TestCase
  test "links point at the host of the resource URI, over its scheme" do
    assert_equal({ protocol: "https", host: "mail.example.org" }, PublicUrl.url_options("https://mail.example.org/mcp"))
  end

  test "a port clients have to use stays in the links" do
    assert_equal({ protocol: "https", host: "mail.example.org", port: 8443 },
      PublicUrl.url_options("https://mail.example.org:8443/mcp"))
  end
end
