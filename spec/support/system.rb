require "capybara/cuprite"
require "action_text/system_test_helper"

# System specs drive headless Chrome over CDP (Cuprite). BROWSER_PATH picks
# the binary; locally it defaults to Chrome Dev when installed.
chrome_dev = "/Applications/Google Chrome Dev.app/Contents/MacOS/Google Chrome Dev"
Capybara.register_driver(:headless_chrome) do |app|
  Capybara::Cuprite::Driver.new(app, window_size: [ 1400, 1000 ], headless: !ENV["HEADFUL"],
    browser_path: ENV["BROWSER_PATH"] || (chrome_dev if File.exist?(chrome_dev)),
    process_timeout: 30, timeout: 15, js_errors: true, browser_options: { "no-sandbox" => nil })
end
Capybara.default_max_wait_time = 5
Capybara.enable_aria_label = true
Capybara.server = :puma, { Silent: true }

module SystemHelpers
  def sign_in_as(user, password: AppHelpers::PASSWORD)
    visit new_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: password
    click_button "Sign in"
    expect(page).to have_text("Signed in.")
    user
  end
end

RSpec.configure do |config|
  config.include SystemHelpers, type: :system
  config.include ActionText::SystemTestHelper, type: :system
  config.before(:each, type: :system) do
    driven_by :headless_chrome
    # The browser asks for English pages.
    page.driver.browser.headers.set("Accept-Language" => "en")
  end
end
