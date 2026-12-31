require "test_helper"
require Rails.root.join("config/mailer_settings").to_s

# Production reads how the app sends its own mail from the environment.
class MailerSettingsTest < ActiveSupport::TestCase
  URI_ENV = { "HITCH_RESOURCE_URI" => "https://mail.example.org:8443/mcp" }.freeze

  test "without SMTP_ADDRESS delivery stays on the local server" do
    assert_equal({ openssl_verify_mode: OpenSSL::SSL::VERIFY_NONE }, MailerSettings.smtp({ "SMTP_ADDRESS" => "" }))
  end

  test "a named server with a login requires STARTTLS and a verified certificate" do
    env = URI_ENV.merge("SMTP_ADDRESS" => "smtp.example.org", "SMTP_PORT" => "",
      "SMTP_USERNAME" => "app@example.org", "SMTP_PASSWORD" => "made-up")

    assert_equal({ address: "smtp.example.org", port: 587, domain: "mail.example.org", enable_starttls: :always,
      user_name: "app@example.org", password: "made-up", authentication: :plain }, MailerSettings.smtp(env))
  end

  test "port 465 speaks TLS from the start" do
    env = URI_ENV.merge("SMTP_ADDRESS" => "smtp.example.org", "SMTP_PORT" => "465",
      "SMTP_USERNAME" => "app@example.org", "SMTP_PASSWORD" => "made-up")

    settings = MailerSettings.smtp(env)

    assert settings[:tls]
    assert_not settings.key?(:enable_starttls)
  end

  test "a relay without a login gets no credentials" do
    env = URI_ENV.merge("SMTP_ADDRESS" => "relay.example.org", "SMTP_PORT" => "25", "SMTP_USERNAME" => "")

    assert_equal({ address: "relay.example.org", port: 25, domain: "mail.example.org" }, MailerSettings.smtp(env))
  end

  test "a port that is not a number or a missing password stops the boot" do
    assert_raises(ArgumentError) { MailerSettings.smtp({ "SMTP_ADDRESS" => "smtp.example.org", "SMTP_PORT" => "smtps" }) }
    assert_raises(KeyError) { MailerSettings.smtp({ "SMTP_ADDRESS" => "smtp.example.org", "SMTP_USERNAME" => "app" }) }
  end

  test "the sender is on the public host unless MAILER_FROM names one" do
    assert_equal "no-reply@mail.example.org", MailerSettings.sender_address(URI_ENV)
    assert_equal "no-reply@mcp4mail.online", MailerSettings.sender_address({})
    assert_equal "app@example.org", MailerSettings.sender_address(URI_ENV.merge("MAILER_FROM" => "app@example.org"))
  end

  test "app mail is not sent from the placeholder address" do
    assert_equal [ MailerSettings.sender_address ], PasswordsMailer.reset(users(:one)).from
  end
end
