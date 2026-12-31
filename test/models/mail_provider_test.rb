require "test_helper"

class MailProviderTest < ActiveSupport::TestCase
  test "presets cover the common providers" do
    assert_equal "imap.seznam.cz", MailProvider.find("seznam").host
    assert_equal "imap.gmail.com", MailProvider.find("gmail").host
    assert_equal "outlook.office365.com", MailProvider.find("outlook").host
    assert_nil MailProvider.find("nope")
  end

  test "every preset has a hint in every locale" do
    I18n.available_locales.each do |locale|
      MailProvider.all.each do |preset|
        assert I18n.exists?("mail_accounts.providers.#{preset.key}", locale), "#{locale}: missing hint for #{preset.key}"
      end
    end
  end

  test "the form offers only presets with a server to fill in" do
    assert_includes MailProvider.selectable.map(&:key), "gmail"
    assert_not_includes MailProvider.selectable.map(&:key), "cpanel"
  end

  test "Outlook is not in the form: the dropdown must not promise a working server" do
    # Microsoft retired Basic Auth for outlook.com / Microsoft 365 on
    # 16 September 2024; only OAuth2 IMAP works now, and mcp4mail does not
    # support it. The preset is still findable (docs and the autodetect
    # message need it) but must not be selectable, otherwise the form would
    # offer an entry whose only possible outcome is the oauth_required error.
    assert_not_includes MailProvider.selectable.map(&:key), "outlook"
    assert MailProvider.find("outlook")
  end
end
