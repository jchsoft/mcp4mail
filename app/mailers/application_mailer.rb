require Rails.root.join("config/mailer_settings").to_s

class ApplicationMailer < ActionMailer::Base
  default from: MailerSettings.sender_address
  layout "mailer"
end
