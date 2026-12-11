source "https://rubygems.org"

gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "pg", "~> 1.7"
gem "puma", ">= 5.0"
gem "bootsnap", require: false
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Front end: Hotwire, no Node build.
gem "propshaft"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "tailwindcss-rails"
gem "view_component"       # UI components with previews and specs (app/components)
gem "rails-i18n"           # built-in messages in Indonesian

# Database-backed cache, jobs and Action Cable (no Redis).
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"
gem "mission_control-jobs" # /jobs dashboard for admins

# Domain.
gem "argon2"                     # argon2id password hashes (PHC, compatible with the Go/Nest versions)
gem "rotp"                       # TOTP two-factor
gem "rqrcode"                    # 2FA QR code as inline SVG
gem "aws-sdk-s3", require: false # Active Storage on MinIO / S3
gem "caxlsx", require: false     # .xlsx export
gem "csv"                        # bundled gem since Ruby 3.4
gem "jwt"                        # FCM service-account grant (and API access tokens)

# Operations.
gem "sentry-ruby"
gem "sentry-rails"
gem "lograge"                    # one JSON line per request in production
gem "kamal", require: false
gem "thruster", require: false

# JSON API for mobile clients (remove with app/controllers/api, see README).
gem "rack-cors"                  # only active when CORS_ORIGIN is set

group :development, :test do
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"
  gem "dotenv"                   # .env in development and test only
  gem "rspec-rails"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end

group :test do
  gem "capybara"
  gem "cuprite"                  # headless Chrome over CDP for system specs
  gem "webmock"
end
