ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "passwordless/test_helpers"
require "webmock/minitest"

# Disable all HTTP requests in tests, but allow localhost for Capybara
WebMock.disable_net_connect!(allow_localhost: true)

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper

    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    def sign_in(user, skip_visit: false)
      visit users_sign_in_path unless skip_visit

      # submit email
      fill_in "Email address", with: "user@example.com"
      within "main" do
        click_on "Sign in"
      end
      assert_text "We've sent you an email with a secret token"

      # submit token
      token = ActionMailer::Base.deliveries.last.body.to_s.match(/sign in: ([^\n]+)\n/)[1]
      fill_in "Token", with: token
      click_on "Confirm"

      assert_link "Sign out"
    end

    # Only use this method when we can't use the page's content to synchronize
    def wait_for_turbo
      has_selector? "html[aria-busy]"
      assert_no_selector "html[aria-busy]"
    end

    def with_mocked_const(const_name, value)
      mod = const_name.deconstantize.constantize
      const_name = const_name.demodulize
      original_value = mod.const_get(const_name)
      silence_warnings { mod.const_set(const_name, value) }
      yield
    ensure
      silence_warnings { mod.const_set(const_name, original_value) }
    end
  end
end

module ChromeResetWithoutWildcard
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
    return unless params[:storageTypes].include?("local_storage")

    super(cmd, { origin: Capybara.current_session.server.base_url, storageTypes: "local_storage" })
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcard)
