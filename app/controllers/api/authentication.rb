module Api
  # Requires `Authorization: Bearer <access token>` unless a controller opts out
  # with `allow_unauthenticated_access`. The caller lands in Current.
  module Authentication
    extend ActiveSupport::Concern

    SessionUserGone = AppError.define(:unauthorized, "SESSION_USER_NOT_FOUND", "The signed-in user no longer exists or is inactive")

    included do
      before_action :authenticate!
    end

    class_methods do
      def allow_unauthenticated_access(**options) = skip_before_action(:authenticate!, **options)
    end

    private

    def authenticate!
      token = request.authorization.to_s[/\ABearer (.+)\z/, 1]
      claims = token && AccessToken.decode(token)
      raise AppError::Unauthorized unless claims
      Current.user_id, Current.role_id, Current.session_id = claims.values_at("sub", "roleId", "sid")
    end

    # The caller, as long as it may still sign in: a user deactivated or
    # deleted mid-session loses self-service at once, not at token expiry.
    def current_user
      @current_user ||= User.find_by(id: Current.user_id).tap do |user|
        raise SessionUserGone unless user&.can_authenticate? && !user.deleted?
      end
    end
  end
end
