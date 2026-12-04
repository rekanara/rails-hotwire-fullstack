require "uri"

# Typed view of the runtime configuration, validated once at boot (fail fast
# on bad config). Read it anywhere as `Rails.configuration.app`.
#
# Each key is looked up in the encrypted credentials first (lower-case, e.g.
# `smtp_password:`), then in ENV (`SMTP_PASSWORD`). Secrets belong in
# credentials; ENV is the fallback for platforms that inject them (CI, Kamal).
AppConfig = Data.define(
  :app_url, :cors_origins, :trust_proxy,
  :super_admin_email, :super_admin_password,
  :smtp_host, :smtp_port, :smtp_username, :smtp_password, :smtp_from,
  :throttle_limit, :login_throttle_limit, :webhook_throttle_limit,
  :storage_service, :s3_endpoint, :s3_access_key, :s3_secret_key, :s3_bucket, :s3_region,
  :firebase_service_account_path,
  :midtrans_server_key, :midtrans_production,
  :sentry_dsn, :sentry_environment, :version
) do
  def self.load(credentials: {}, env: ENV, rails_env: Rails.env)
    errors = []
    str = ->(key, default = nil) { credentials[key.downcase.to_sym].to_s.strip.presence || env[key].to_s.strip.presence || default }
    num = lambda do |key, default|
      Integer(str.(key, default.to_s))
    rescue ArgumentError
      errors << "#{key} must be a number"
      default
    end
    bool = ->(key) { str.(key, "false") == "true" }

    config = new(
      app_url: str.("APP_URL", "http://localhost:3020").delete_suffix("/"),
      cors_origins: str.("CORS_ORIGIN", "").split(",").map(&:strip).reject(&:empty?),
      trust_proxy: bool.("TRUST_PROXY"),
      super_admin_email: str.("SUPER_ADMIN_EMAIL", "").downcase,
      super_admin_password: str.("SUPER_ADMIN_PASSWORD", ""),
      smtp_host: str.("SMTP_HOST"),
      smtp_port: num.("SMTP_PORT", 1025),
      smtp_username: str.("SMTP_USERNAME"),
      smtp_password: str.("SMTP_PASSWORD"),
      smtp_from: str.("SMTP_FROM", "noreply@app.local"),
      throttle_limit: num.("THROTTLE_LIMIT", 300),
      login_throttle_limit: num.("LOGIN_THROTTLE_LIMIT", 10),
      webhook_throttle_limit: num.("WEBHOOK_THROTTLE_LIMIT", 300),
      storage_service: str.("STORAGE_SERVICE", rails_env.to_s == "test" ? "test" : "local"),
      s3_endpoint: str.("S3_ENDPOINT"),
      s3_access_key: str.("S3_ACCESS_KEY"),
      s3_secret_key: str.("S3_SECRET_KEY"),
      s3_bucket: str.("S3_BUCKET", "app"),
      s3_region: str.("S3_REGION", "us-east-1"),
      firebase_service_account_path: str.("FIREBASE_SERVICE_ACCOUNT_PATH"),
      midtrans_server_key: str.("MIDTRANS_SERVER_KEY"),
      midtrans_production: bool.("MIDTRANS_IS_PRODUCTION"),
      sentry_dsn: str.("SENTRY_DSN"),
      sentry_environment: str.("SENTRY_ENVIRONMENT", rails_env.to_s),
      version: str.("APP_VERSION")
    )

    errors << "APP_URL must be an http(s) URL" unless config.app_url.match?(%r{\Ahttps?://[^/\s]+\z})
    errors << "SMTP_FROM must be an email" unless config.smtp_from.match?(URI::MailTo::EMAIL_REGEXP)
    errors << "STORAGE_SERVICE must be local, test or s3" unless %w[local test s3].include?(config.storage_service)
    if config.storage_service == "s3" && [ config.s3_access_key, config.s3_secret_key ].any?(&:blank?)
      errors << "S3_ACCESS_KEY and S3_SECRET_KEY are required when STORAGE_SERVICE=s3"
    end
    raise ArgumentError, "invalid config: #{errors.join('; ')}" if errors.any?

    config
  end

  def payment? = midtrans_server_key.present?
  def push? = firebase_service_account_path.present?
  def mailer? = smtp_host.present?
  def app_uri = URI(app_url)
end
