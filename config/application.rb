require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_text/engine"
require "action_view/railtie"
require "action_cable/engine"

Bundler.require(*Rails.groups)

require_relative "../lib/app_config"

module HotwireFullstack
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks])

    config.app = AppConfig.load(credentials:)
    app = config.app

    config.time_zone = "Asia/Jakarta"
    config.i18n.available_locales = %i[id en]
    config.i18n.default_locale = :id
    config.i18n.fallbacks = [ :en ]
    config.i18n.raise_on_missing_translations = :strict unless Rails.env.production?

    config.generators do |g|
      g.orm :active_record, primary_key_type: :uuid
      g.test_framework :rspec
      g.system_tests = nil
    end

    # One Postgres database holds everything: app tables plus Solid Queue,
    # Solid Cache and Solid Cable (see db/migrate).
    config.active_job.queue_adapter = :solid_queue
    config.cache_store = :solid_cache_store
    config.active_storage.service = app.storage_service.to_sym
    config.active_storage.variant_processor = :disabled

    default_url = { host: app.app_uri.host, port: app.app_uri.port, protocol: app.app_uri.scheme }
    config.action_mailer.default_url_options = default_url
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = {
      address: app.smtp_host, port: app.smtp_port, user_name: app.smtp_username, password: app.smtp_password,
      authentication: (app.smtp_username ? :plain : nil), open_timeout: 15, read_timeout: 15
    }.compact
    config.action_mailer.perform_deliveries = app.mailer?
    config.action_mailer.deliver_later_queue_name = "mailers"

    # Behind Thruster/kamal-proxy the client IP comes from X-Forwarded-For.
    config.action_dispatch.trusted_proxies = ActionDispatch::RemoteIp::TRUSTED_PROXIES if app.trust_proxy

    config.mission_control.jobs.http_basic_auth_enabled = false
    config.mission_control.jobs.base_controller_class = "Admin::JobsBaseController"
  end
end
