# JSON API wiring (delete with the rest of the API, see README).

# Spent refresh tokens go with the daily cleanup.
Rails.application.config.to_prepare do
  Maintenance.purgers[:refreshTokens] = ->(cutoff) { Api::RefreshToken.purge(cutoff) }
end

# Browser clients on other origins (an SPA): only when CORS_ORIGIN is set.
if Rails.configuration.app.cors_origins.any?
  Rails.application.config.middleware.insert_before 0, Rack::Cors do
    allow do
      origins(*Rails.configuration.app.cors_origins)
      resource "/api/*", headers: %w[Authorization Content-Type X-Client X-Request-Id], methods: :any, credentials: true
    end
  end
end

# The refresh cookie is Secure; write it over plain http too outside
# production (local clients, request specs).
ActionDispatch::Cookies::CookieJar.always_write_cookie = true unless Rails.env.production?
