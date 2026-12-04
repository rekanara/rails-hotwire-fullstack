# Credential checks (sign-in, 2FA codes, password reset, invites, password
# changes) share one per-IP bucket, apart from the global limit, so a stolen
# session can't become a fast password oracle either.
module LoginThrottle
  extend ActiveSupport::Concern

  class_methods do
    def throttle_logins(**options)
      rate_limit to: Rails.configuration.app.login_throttle_limit, within: 1.minute, scope: "login",
        with: -> { too_many_requests }, **options
    end
  end
end
