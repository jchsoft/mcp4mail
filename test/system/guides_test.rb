require "application_system_test_case"

class GuidesTest < ApplicationSystemTestCase
  test "visitor opens the Seznam guide from the guides index" do
    visit guides_url

    assert_selector "h1", text: "Set up your mailbox"
    click_link "Seznam.cz (Email.cz)"

    assert_current_path guide_path("seznam")
    assert_selector "h1", text: "Seznam.cz (Email.cz)"
    assert_text "imap.seznam.cz"
    assert_selector ".guide-prose h2", text: "1. Switch on IMAP in Seznam"
    assert_link "Connect a mailbox", href: new_mail_account_path
    assert_link "← All guides", href: guides_path
  end

  # Czech runs longer than English, and the guides carry tables of long host
  # names. Each Czech guide is loaded in an iframe exactly 375px wide (headless
  # Firefox will not make a window that narrow, see test/CLAUDE.md) and must not
  # scroll sideways.
  test "every Czech guide fits a phone without scrolling sideways" do
    page.driver.browser.manage.window.resize_to(560, 1000)

    I18n.with_locale(:cs) { Guide.all }.each do |guide|
      url = guide_url(guide, locale: :cs)
      visit url
      page.execute_script(<<~JS, url)
        document.body.replaceChildren();
        const frame = document.createElement("iframe");
        frame.id = "viewport";
        frame.style.cssText = "width:375px;height:900px;border:0;display:block";
        frame.src = arguments[0];
        document.body.appendChild(frame);
      JS

      within_frame(find("#viewport")) do
        assert_selector "h1", text: guide.title
        overflow = evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
        assert_operator overflow, :<=, 0, "#{guide.provider} in Czech scrolls sideways by #{overflow}px at 375px"
      end
    end
  end
end
