# IMAP settings of the providers people actually use, so that "add mailbox" does not
# start with looking up a host name. Each preset has a translated hint under
# mail_accounts.providers.<key> for the step users trip over (IMAP switched off,
# app password required).
class MailProvider
  Preset = Data.define(:key, :name, :host, :port, :ssl, :selectable)

  PRESETS = [
    Preset.new(key: "seznam", name: "Seznam.cz (Email.cz)", host: "imap.seznam.cz", port: 993, ssl: true, selectable: true),
    Preset.new(key: "gmail", name: "Gmail / Google Workspace", host: "imap.gmail.com", port: 993, ssl: true, selectable: true),
    # Outlook.com and Microsoft 365 are kept here so docs and the autodetect
    # fallback can name them, but the dropdown hides the entry: Microsoft
    # retired Basic Auth on 16 September 2024, and the only path that works
    # (OAuth2) is not implemented in mcp4mail. A preset that no longer reaches
    # a working server must not look like a working option.
    Preset.new(key: "outlook", name: "Outlook.com / Microsoft 365", host: "outlook.office365.com", port: 993, ssl: true, selectable: false),
    Preset.new(key: "icloud", name: "iCloud Mail", host: "imap.mail.me.com", port: 993, ssl: true, selectable: true),
    Preset.new(key: "yahoo", name: "Yahoo Mail", host: "imap.mail.yahoo.com", port: 993, ssl: true, selectable: true),
    Preset.new(key: "centrum", name: "Centrum.cz", host: "imap.centrum.cz", port: 993, ssl: true, selectable: true),
    Preset.new(key: "volny", name: "Volný.cz", host: "imap.volny.cz", port: 993, ssl: true, selectable: true),
    Preset.new(key: "forpsi", name: "Forpsi", host: "imap.forpsi.com", port: 993, ssl: true, selectable: true),
    Preset.new(key: "active24", name: "Active24", host: "imap.active24.com", port: 993, ssl: true, selectable: true),
    Preset.new(key: "cpanel", name: "cPanel / Plesk / DirectAdmin", host: nil, port: 993, ssl: true, selectable: false)
  ].freeze

  def self.all
    PRESETS
  end

  def self.find(key)
    PRESETS.find { |preset| preset.key == key }
  end

  # The presets the new-mailbox form offers. Two are hidden: a preset with no
  # host (cPanel-style servers where the host is for the user to fill in) has
  # nothing to drop into the form, and Outlook because the dropdown would
  # otherwise promise a working server that no longer exists. The autodetect
  # and the connection-problem message still cover the hidden Outlook case.
  def self.selectable
    PRESETS.select(&:selectable).select(&:host)
  end
end
