module ApplicationCable
  # Only signed-in browsers get a socket; Turbo Stream names are signed, so a
  # user can only subscribe to streams the server rendered for them.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      session = Session.resume(cookies.signed[Authentication::COOKIE])
      reject_unauthorized_connection unless session
      self.current_user = session.user
    end
  end
end
