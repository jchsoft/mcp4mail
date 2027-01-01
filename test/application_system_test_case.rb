require "test_helper"

# Screenshots
#
# One way to take one: `screenshot!("<area>-<screen>-<locale>[-<width>]")`, e.g.
# `screenshot!("landing-home-en")` or `screenshot!("landing-home-cs-375")`. The
# name is the whole identity of the file. No timestamps and no counters, so a
# capture from one run can be diffed against the same capture from the next; a
# second capture under the same name overwrites the first.
#
# Everything lands in tmp/screenshots (Capybara.save_path), which is also where
# Rails puts the implicit failure screenshots, so failures and deliberate
# captures share one directory and one CI artifact. tmp/responsive is gone.
#
# Widths below ~500 CSS px cannot be had by resizing headless Firefox, so the
# 375px captures in landing_responsive_test.rb load the page in an iframe of the
# exact width. That trick needs the test's own measuring helpers around it, so it
# stays in that test; it only borrows `screenshot_path` for where to write.

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # Rails runs test:prepare, and with it tailwindcss:build, only when no test
  # path is given, and bin/ci ends with assets:clobber. So after a CI run,
  # `bin/rails test test/system/some_test.rb` served every page unstyled and the
  # layout tests measured bare HTML (task #12862). Build the stylesheet here
  # whenever it is missing, so a single file runs against the real CSS.
  unless Rails.root.join("app/assets/builds/tailwind.css").exist?
    system("bin/rails", "tailwindcss:build", chdir: Rails.root.to_s, exception: true)
  end

  Capybara.save_path = Rails.root.join("tmp/screenshots").to_s

  # Captures the current page under a deterministic name and returns the path.
  def screenshot!(name)
    path = screenshot_path(name)
    page.save_screenshot(path.to_s)
    path
  end

  def screenshot_path(name)
    FileUtils.mkdir_p(Capybara.save_path)
    Pathname.new(Capybara.save_path).join("#{name}.png")
  end

  # The activity list is a turbo-frame with loading: "lazy", so opening the
  # disclosure only starts the fetch: the frame keeps its role="status"
  # placeholder until the response lands, and a test that reads the list right
  # after the click is racing it. The 5s default lost that race on GitHub's
  # runner in the system-test job of pull request #98 (task #12826): the failure
  # screenshot still showed the placeholder. Waiting for the placeholder to go
  # is waiting for the fetch, whenever it started, and a poll that arrives after
  # the response landed passes straight away.
  #
  # The wait is scoped to the card that was opened: every other card's frame is
  # lazy too and keeps its placeholder until its own disclosure is clicked, so a
  # page-wide wait would never finish.
  #
  # With several Firefoxes running side by side (pull request #102) the first
  # fetch was sometimes never made or never landed, and the placeholder was
  # still there after the full 15s (task #13034). So the frame is asked once
  # more, the same way Turbo reloads a frame, before the test gives up on it.
  #
  # A lazy frame only fetches once it scrolls into the viewport. On GitHub's
  # runner the Czech mailboxes page left the opened disclosure at the very
  # bottom of the window, its frame below the fold, so neither the first fetch
  # nor the reload ever started (pull request #120, task #13329). The frame is
  # scrolled to the middle of the window before the wait.
  def open_activity_disclosure(label)
    summary = find("summary", text: label, match: :first)
    summary.click
    details = summary.ancestor("details")
    frame = details.find("turbo-frame", match: :first)
    scroll_to frame, align: :center
    return if details.has_no_selector?("turbo-frame [role='status']", wait: 15)

    frame.execute_script("this.reload()")
    details.assert_no_selector "turbo-frame [role='status']", wait: 15
  end

  # Under the same load geckodriver now and then gives up on a navigation
  # before the page even starts to unload ("Navigation timed out after 1000
  # ms", task #13034), in whichever test happens to be visiting at the time.
  # The page was never reached, so asking for it again is safe; a second
  # timeout is a real one and fails the test.
  def visit(...)
    super(...)
  rescue Selenium::WebDriver::Error::TimeoutError
    super(...)
  end

  # One process, however many tests there are. Minitest parallelises a file set
  # over 50 tests by default, and the accessibility pass of task #12708 took the
  # system suite past that line: eight headless Firefoxes on one machine started
  # dropping clicks, so sign-ins landed back on /session/new and anchor links
  # left the URL unchanged, in tests that had nothing to do with the change.
  # The unit suite in test/test_helper.rb keeps its workers; only browsers are
  # too heavy to run eight at a time.
  if ENV["GH_CI"]
    parallelize(workers: 1)
  else
    parallelize(workers: [(Etc.nprocessors / 2.5).round, 1].max)
  end

  # Capybara's 2s default is enough on a developer machine and short on GitHub's
  # shared runner: the system-test job failed twice on the landing header anchors
  # (task #12817), once with a click that never registered and once with the link
  # not found at all, in tests the pull request did not touch, and neither
  # reproduced locally. The finders get room instead; a passing test still waits
  # no longer than it did.
  Capybara.default_max_wait_time = 5

  # Capybara re-asks the browser for the DOM every 0.01s while a matcher waits,
  # about 100 times a second per worker. With several headless Firefoxes, their
  # geckodrivers and Pumas running in parallel, that polling competes with the
  # browsers for CPU, which slows the pages and so adds more polling. 0.1s is
  # still fast enough for a passing test and leaves the CPU to the browsers.
  Capybara.default_retry_interval = 0.1

  # Pages follow Accept-Language, so pin the browser to English instead of the machine's locale.
  #
  # And ask for reduced motion: the hero's chat mock then stays the finished
  # conversation the server rendered (task #13334), so the screenshots, axe and
  # layout measurements see the same page every run instead of whichever frame
  # of the animation they caught. A test about an animation itself calls
  # `driven_with_motion` for a browser without it.
  driven_by :selenium, using: :headless_firefox, screen_size: [1400, 1400] do |options|
    options.add_preference("intl.accept_languages", "en")
    options.add_preference("ui.prefersReducedMotion", 1)
  end

  # A worker reuses one browser for every test it runs, and several phone tests
  # (home_test's open_phone_frame, internal_responsive_test, hitch_screens_phone_test)
  # shrink the window without growing it back. The next test then saw a ~455px
  # page with the header links collapsed: LandingWhyTest failed with "Unable to
  # find link Why" under seed 46562 (backlog refill 2026-W47). Every test starts
  # at the size driven_by asked for.
  setup { page.current_window.resize_to(1400, 1400) }

  # Capybara's reset deletes the cookies of whatever page the browser is on when
  # the previous test ends, and a response still in flight from that test can set
  # the session cookie again after the delete. On GitHub's runner the next test
  # then opened /session/new in Czech, the session still carrying locale=cs from
  # a Czech test, and could not find the English placeholder (task #16477, main
  # at cc87043). Every test starts on our own host with no cookies: /up is the
  # health check, which never touches the session.
  setup do
    visit rails_health_check_path
    page.driver.browser.manage.delete_all_cookies
  end

  # Firefox reads prefers-reduced-motion from a profile preference a running
  # session cannot flip, so motion needs a browser of its own. The name keeps
  # Capybara from handing back the reduced-motion driver registered above,
  # and `ui.prefersReducedMotion: 0` overrides Firefox's default of "ask for
  # reduced motion" so the visitor's opt-out in the stylesheet (e.g. the
  # `.faq-mark` transition that task #17982 pins to 0.2s) actually allows
  # animation.
  def self.driven_with_motion
    driven_by :selenium, using: :headless_firefox, screen_size: [1400, 1400], options: { name: :headless_firefox_with_motion } do |options|
      options.add_preference("intl.accept_languages", "en")
      options.add_preference("ui.prefersReducedMotion", 0)
    end
  end
end
