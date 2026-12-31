require_relative "public_url"

# How the app sends its own mail (password reset, send approval, export link, new-client notice,
# error mails), read from the environment so a self-hoster fills in .env and edits no code.
# Mail sent from a connected mailbox does not go through here.
module MailerSettings
  DEFAULT_RESOURCE_URI = "https://mcp4mail.online/mcp"
  IMPLICIT_TLS_PORT = 465

  # Without SMTP_ADDRESS delivery stays on localhost:25 with an unverified certificate, which is
  # what a local mail server needs. A named server is verified, and a password is never sent to it
  # without TLS.
  def self.smtp(env = ENV)
    address = env["SMTP_ADDRESS"].presence
    return { openssl_verify_mode: OpenSSL::SSL::VERIFY_NONE } unless address

    port = Integer(env["SMTP_PORT"].presence || 587)
    settings = { address: address, port: port, domain: host(env) }
    settings[:tls] = true if port == IMPLICIT_TLS_PORT

    user_name = env["SMTP_USERNAME"].presence
    return settings unless user_name

    settings[:enable_starttls] = :always unless settings[:tls]
    settings.merge(user_name: user_name, password: env.fetch("SMTP_PASSWORD"), authentication: :plain)
  end

  def self.sender_address(env = ENV)
    env["MAILER_FROM"].presence || "no-reply@#{host(env)}"
  end

  def self.host(env)
    PublicUrl.url_options(env["HITCH_RESOURCE_URI"].presence || DEFAULT_RESOURCE_URI).fetch(:host)
  end
  private_class_method :host
end
