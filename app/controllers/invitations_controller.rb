# Accepting an invite: the invited user picks a name and password.
class InvitationsController < ApplicationController
  include LoginThrottle

  allow_unauthenticated_access
  throttle_logins only: :update
  before_action :set_invitation
  layout "auth"

  def show
    @user = @invitation.user
  end

  def update
    @user = User.accept_invite!(params[:token], full_name: params[:full_name], password: params[:password],
                                password_confirmation: params[:password_confirmation])
    AuditLog.record("auth.invite_accepted", "user", @user.id)
    redirect_to new_session_path, notice: t(".accepted")
  rescue ActiveRecord::RecordInvalid => e
    @user = e.record
    render :show, status: :unprocessable_content
  end

  private

  def set_invitation
    @invitation = UserToken.find_link(UserToken::INVITE, params[:token])
    redirect_to new_session_path, alert: t("errors.codes.INVALID_TOKEN") unless @invitation
  end
end
