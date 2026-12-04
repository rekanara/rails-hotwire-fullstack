# Error tracking, only when SENTRY_DSN is set (credentials or ENV).
if (dsn = Rails.configuration.app.sentry_dsn)
  Sentry.init do |config|
    config.dsn = dsn
    config.environment = Rails.configuration.app.sentry_environment
    config.release = Rails.configuration.app.version
    config.breadcrumbs_logger = %i[active_support_logger http_logger]
    config.send_default_pii = false
    config.traces_sample_rate = ENV.fetch("SENTRY_TRACES_SAMPLE_RATE", "0.1").to_f
  end
end
