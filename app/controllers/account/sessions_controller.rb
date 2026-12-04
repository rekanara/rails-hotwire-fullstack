module Account
  # Where the user is signed in (browsers and mobile apps), with sign-out.
  class SessionsController < ApplicationController
    def index
      @sessions = current_user.sessions.active.where(created_at: Policy::WEB_SESSION_TTL.ago..).newest_first
      @devices = current_user.devices.order(updated_at: :desc)
    end

    def destroy
      session = current_user.sessions.active.find_by(id: params[:id]) or raise Session::NotFound
      session.revoke!
      audit "account.session.revoke", "session", session.id
      return terminate_and_leave if session.id == Current.session_id
      redirect_to account_sessions_path, notice: t(".revoked"), status: :see_other
    end

    def destroy_others
      current_user.revoke_sessions!(except: Current.session_id)
      audit "account.sessions.revoke_others", "session", Current.session_id
      redirect_to account_sessions_path, notice: t(".revoked_others"), status: :see_other
    end

    private

    def terminate_and_leave
      terminate_session
      redirect_to new_session_path, status: :see_other
    end
  end
end
