# The whole stack runs against TEST_DATABASE_URL, each example in a
# rolled-back transaction (system specs share the connection with the
# in-process server). Env set here wins over .env (dotenv never overrides).
ENV["RAILS_ENV"] ||= "test"
ENV["MIDTRANS_SERVER_KEY"] = "test-server-key"
ENV["APP_URL"] = "http://web.test"
ENV["THROTTLE_LIMIT"] = ENV["LOGIN_THROTTLE_LIMIT"] = "100000"
ENV["SENTRY_DSN"] = ""
ENV["FIREBASE_SERVICE_ACCOUNT_PATH"] = ""
ENV["STORAGE_SERVICE"] = "test"
require "spec_helper"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"
require "view_component/test_helpers"
require "capybara/rspec"
require "webmock/rspec"
WebMock.disable_net_connect!(allow_localhost: true, allow: [ /127\.0\.0\.1/ ])
Rails.root.glob("{spec/support,spec/api/support}/**/*.rb").sort.each { require it }

ActiveRecord::Migration.maintain_test_schema!

RSpec.configure do |config|
  # Start from empty tables (db:prepare may have seeded the test database).
  config.before(:suite) do
    conn = ActiveRecord::Base.connection
    conn.truncate_tables(*(conn.tables - %w[schema_migrations ar_internal_metadata]))
  end
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!
  config.include AppHelpers
  config.include ActiveSupport::Testing::TimeHelpers
  config.include ViewComponent::TestHelpers, type: :component
  config.include Capybara::RSpecMatchers, type: :component
  config.before do
    Rails.cache.clear
    ActionMailer::Base.deliveries.clear
    I18n.locale = I18n.default_locale
  end
end
