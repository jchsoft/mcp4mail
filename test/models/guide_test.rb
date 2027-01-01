require "test_helper"

class GuideTest < ActiveSupport::TestCase
  test "reads the front-matter of every guide file" do
    guide = Guide.find("seznam")

    assert_equal "Seznam.cz (Email.cz)", guide.title
    assert_equal "imap.seznam.cz", guide.imap_host
    assert_not guide.needs_app_password?
    assert_equal "seznam", guide.to_param
    assert_match "<h2", guide.html
  end

  test "every guide has a unique provider, a summary and the IMAP front-matter" do
    guides = Guide.all

    assert_equal guides.map(&:provider).uniq, guides.map(&:provider)
    guides.each do |guide|
      assert guide.summary.present?, "#{guide.provider} has no summary"
      assert_match(/\A[a-zA-Z0-9.-]+\z/, guide.imap_host, "#{guide.provider} has no imap_host")
      assert_includes [ true, false ], guide.needs_app_password?, "#{guide.provider} has no needs_app_password"
    end
  end

  test "all is sorted by the order field" do
    orders = Guide.all.map(&:order)

    assert_equal orders.sort, orders
  end

  test "the Gmail guide leads with the direct 2-Step Verification and app password links" do
    html = Guide.find("gmail").html

    assert_includes html, 'href="https://myaccount.google.com/signinoptions/twosv"'
    assert_includes html, 'href="https://myaccount.google.com/apppasswords"'
    assert_operator html.index("signinoptions/twosv"), :<, html.index("apppasswords")
  end

  test "the Gmail guide quotes Google's error screens and walks a Workspace admin through 2SV and IMAP" do
    html = Guide.find("gmail").html

    assert_includes html, "The setting you are looking for is not available for your account"
    assert_includes html, "Nastavení, které hledáte, pro váš účet není k dispozici."
    assert_includes html, "2-Step Verification is not allowed for this account"
    assert_includes html, "Dvoufázové ověření pro tento účet není povoleno"
    assert_includes html, 'href="https://admin.google.com/ac/security/2sv"'
    assert_includes html, "Allow users to turn on 2-Step Verification"
    assert_includes html, "POP and IMAP access"
  end

  test "the Czech file is picked under the cs locale" do
    guide = I18n.with_locale(:cs) { Guide.find("gmail") }

    assert_equal "gmail", guide.provider
    assert_match "heslo aplikace", guide.summary
    assert_includes guide.html, "Zapněte dvoufázové ověření"
  end

  test "the English file is the fallback when a guide has no file for the locale" do
    guide = Tempfile.create([ "guide", ".md" ]) do |file|
      file.write("---\ntitle: Example\nprovider: example\nimap_host: imap.example.com\n---\n## Only English\n")
      file.flush
      Guide.from_file(file.path, locale: :cs)
    end

    assert_equal "Example", guide.title
    assert_includes guide.html, "Only English"
  end

  test "every guide has a Czech file that translates the text and keeps the facts" do
    english = I18n.with_locale(:en) { Guide.all }
    czech = I18n.with_locale(:cs) { Guide.all }

    assert_equal english.map(&:provider), czech.map(&:provider)
    english.zip(czech).each do |en, cs|
      assert Guide::CONTENT_DIR.join("#{en.provider}.cs.md").exist?, "#{en.provider} has no Czech file"
      assert_equal [ en.imap_host, en.needs_app_password?, en.order ], [ cs.imap_host, cs.needs_app_password?, cs.order ], en.provider
      assert_not_equal en.body, cs.body, "#{en.provider}.cs.md is not translated"
      assert_not_equal en.summary, cs.summary, "#{en.provider}.cs.md has no Czech summary"
    end
  end

  test "a translation may not carry the facts, so they cannot drift between languages" do
    Dir.mktmpdir do |dir|
      File.write("#{dir}/example.md", "---\ntitle: Example\nprovider: example\nimap_host: imap.example.com\n---\nBody\n")
      File.write("#{dir}/example.cs.md", "---\ntitle: Příklad\nimap_host: imap.example.cz\n---\nTělo\n")

      error = assert_raises(ArgumentError) { Guide.from_file("#{dir}/example.md", locale: :cs) }
      assert_match "imap_host", error.message
    end
  end

  test "the Workspace administrator heading keeps its anchor in both languages" do
    %i[en cs].each do |locale|
      html = I18n.with_locale(locale) { Guide.find("gmail").html }

      assert_includes html, 'id="for-the-google-workspace-administrator"', "#{locale} lost the anchor"
    end
  end

  test "an unknown provider raises RecordNotFound" do
    assert_raises(ActiveRecord::RecordNotFound) { Guide.find("nope") }
  end

  test "a file without front-matter is rejected" do
    Tempfile.create([ "guide", ".md" ]) do |file|
      file.write("# no front-matter\n")
      file.flush
      assert_raises(ArgumentError) { Guide.from_file(file.path) }
    end
  end
end
