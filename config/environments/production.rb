require "active_support/core_ext/integer/time"

Rails.application.configure do
  config.enable_reloading = false
  config.eager_load = true
  config.consider_all_requests_local = false
  config.action_controller.perform_caching = true
  config.public_file_server.headers = { "cache-control" => "public, max-age=#{1.year.to_i}" }

  # kamal-proxy / Thruster terminate TLS: trust X-Forwarded-Proto, then
  # redirect to HTTPS, send HSTS and mark every cookie Secure.
  config.assume_ssl = true
  config.force_ssl = true
  config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Structured logs: one JSON line per request (lograge) to STDOUT.
  config.log_tags = [ :request_id ]
  config.logger = ActiveSupport::TaggedLogging.logger(STDOUT)
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")
  config.silence_healthcheck_path = "/up"
  config.lograge.enabled = true
  config.lograge.formatter = Lograge::Formatters::Json.new
  config.lograge.custom_payload { |controller| { request_id: controller.request.request_id, user_id: Current.user_id } }

  config.active_support.report_deprecations = false
  config.active_record.dump_schema_after_migration = false
  config.active_record.attributes_for_inspect = [ :id ]
  config.action_mailer.raise_delivery_errors = true

  # Allowed hosts: the APP_URL host (plus /up for the proxy health check).
  config.hosts << config.app.app_uri.host
  config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
