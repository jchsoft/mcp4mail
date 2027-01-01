require "uri"

# Where this instance is reached from outside, as Rails url options. Links that leave the app
# (emails, attachment downloads) have no request to take the host from, and HITCH_RESOURCE_URI
# already names the public address, so a self-hoster has nothing else to configure.
module PublicUrl
  def self.url_options(resource_uri)
    uri = URI.parse(resource_uri)
    port = uri.port unless uri.port == uri.default_port

    { protocol: uri.scheme, host: uri.host, port: port }.compact
  end
end
