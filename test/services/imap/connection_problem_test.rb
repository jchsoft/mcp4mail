require "test_helper"

class Imap::ConnectionProblemTest < ActiveSupport::TestCase
  def problem(reason, email = "bob@example.com", raw_response: nil)
    Imap::ConnectionProblem.call(reason: reason, email: email, raw_response: raw_response)
  end

  %w[icloud.com me.com mac.com fastmail.com zoho.com yahoo.com yandex.com gmail.com googlemail.com].each do |domain|
    test "asks #{domain} users for an app-specific password when login is refused" do
      result = problem(:auth_failed, "bob@#{domain}", raw_response: "NO [AUTHENTICATIONFAILED] Invalid credentials")

      assert_equal :app_password, result.key
      assert_match(/app-specific password/, result.message)
      assert_includes result.message, result.provider
    end
  end

  test "names iCloud in its own message" do
    assert_match(/\AiCloud does not accept your normal password here/, problem(:auth_failed, "bob@icloud.com").message)
  end

  %w[seznam.cz email.cz post.cz].each do |domain|
    test "tells #{domain} users to switch IMAP on" do
      %i[auth_failed imap_disabled].each do |reason|
        assert_equal :seznam_imap_off, problem(reason, "bob@#{domain}").key
      end
    end
  end

  test "explains Proton Bridge when no server is found" do
    %w[proton.me protonmail.com pm.me].each do |domain|
      result = problem(:no_server_found, "bob@#{domain}")

      assert_equal :bridge_required, result.key
      assert_match(/Proton Bridge/, result.message)
    end
  end

  test "tells Gmail users to sign in with an app password, not to use another connector" do
    result = problem(:auth_failed, "bob@gmail.com", raw_response: "NO [AUTHENTICATIONFAILED] Invalid credentials (Failure)")

    assert_equal :app_password, result.key
    assert_match(/\AGmail does not accept your normal password here/, result.message)
    assert_equal "gmail", result.guide
  end

  test "blames IMAP or app passwords switched off, possibly by a Workspace admin, when Gmail refuses IMAP" do
    result = problem(:imap_disabled, "bob@gmail.com", raw_response: "NO [ALERT] Your account is not enabled for IMAP use.")

    assert_equal :gmail_imap_off, result.key
    assert_match(/app password/, result.message)
    assert_match(/Google Workspace/, result.message)
  end

  test "keeps Gmail timeouts and missing servers on the generic messages" do
    assert_equal :timeout, problem(:timeout, "bob@gmail.com").key
    assert_equal :unknown_host, problem(:no_server_found, "bob@gmail.com").key
  end

  test "tells Outlook users Microsoft retired Basic Auth and to use the AI client's Outlook connector" do
    # Microsoft retired Basic Auth for outlook.com and the other consumer
    # Microsoft domains on 16 September 2024, and the only path that now works
    # is OAuth2, which mcp4mail does not implement. Every autodetect reason has
    # to land on the same message because the situation is not the user's
    # mistake — the protocol path simply no longer exists.
    %w[outlook.com hotmail.com live.com msn.com].each do |domain|
      %i[auth_failed timeout no_server_found imap_disabled].each do |reason|
        result = problem(reason, "bob@#{domain}")

        assert_equal :oauth_required, result.key, "#{reason} on #{domain} should surface the OAuth-required message"
        assert_match(/September 2024/, result.message)
        assert_match(/OAuth2/, result.message)
        assert_match(/Outlook connector built into your AI client/, result.message)
        assert_equal "Outlook", result.provider
      end
    end
  end

  test "has three distinct generic messages for wrong password, unknown host and timeout" do
    keys = { auth_failed: :wrong_password, no_server_found: :unknown_host, timeout: :timeout }

    keys.each { |reason, key| assert_equal key, problem(reason).key }
    assert_equal 3, keys.keys.map { |reason| problem(reason).message }.uniq.size
    assert_nil problem(:auth_failed).provider
  end

  test "generic IMAP-disabled message" do
    assert_equal :imap_disabled, problem(:imap_disabled).key
  end

  test "an unknown provider whose server asks for an app password gets the generic app-password message" do
    result = problem(:auth_failed, raw_response: "NO Application-specific password required")

    assert_equal :app_password_generic, result.key
  end

  test "keeps a provider's other reasons on the generic messages" do
    assert_equal :timeout, problem(:timeout, "bob@icloud.com").key
  end

  test "matches the domain case-insensitively and copes with a blank address" do
    assert_equal :app_password, problem(:auth_failed, "Bob@ICLOUD.com").key
    assert_equal :unknown_host, problem(:no_server_found, "").key
  end

  test "carries the guide slug once a guide exists for the provider" do
    result = problem(:auth_failed, "bob@icloud.com")

    assert result.guide?
    assert_equal "icloud", result.guide
  end

  test "has no guide slug for a provider without one yet" do
    assert_not problem(:auth_failed, "bob@yandex.com").guide?
  end

  test ".guide_for looks up the provider by domain alone, no reason needed" do
    assert_equal "icloud", Imap::ConnectionProblem.guide_for("bob@ICLOUD.com")
    assert_nil Imap::ConnectionProblem.guide_for("bob@yandex.com")
    assert_nil Imap::ConnectionProblem.guide_for("bob@example.com")
  end

  test "every guide slug in the providers file names an existing guide" do
    slugs = Imap::ConnectionProblem::PROVIDERS.values.filter_map { |entry| entry["guide"] }

    assert_not_empty slugs
    slugs.each { |slug| assert Guide.find(slug), slug }
  end

  test "every message key used by the providers file exists in every locale" do
    I18n.available_locales.each do |locale|
      Imap::ConnectionProblem::PROVIDERS.each_value do |entry|
        entry["messages"].each_value { |key| assert I18n.exists?("imap_problems.#{key}", locale), "#{locale}: #{key}" }
      end
    end
  end
end
