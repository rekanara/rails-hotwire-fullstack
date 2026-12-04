# The Rails session holds flash messages and the pending 2FA challenge only;
# sign-in lives in the signed `session_id` cookie (see Authentication).
Rails.application.config.session_store :cookie_store, key: "_hotwire_session", same_site: :lax, httponly: true
