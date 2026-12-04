# Absolute URLs outside a request (mailers, Turbo broadcasts, jobs, Active
# Storage links in push payloads) point at APP_URL.
Rails.application.routes.default_url_options = Rails.application.config.action_mailer.default_url_options
