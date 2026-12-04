module Account
  # Authenticator-app 2FA: start setup (create), confirm a code (update),
  # regenerate backup codes, and reset / disable (destroy) with the password.
  class TwoFactorsController < ApplicationController
    include LoginThrottle
    throttle_logins only: %i[update backup_codes destroy]
    before_action :set_two_factor

    def show
      @backup_codes = flash[:backup_codes]
      @remaining = current_user.backup_codes.unused.count
    end

    def create
      raise TwoFactor::AlreadyEnabled if @two_factor&.enabled?
      TwoFactor.enroll!(current_user)
      redirect_to account_two_factor_path, status: :see_other
    end

    def update
      raise TwoFactor::InvalidCode if @two_factor.nil? || @two_factor.enabled? || !@two_factor.verify(params[:code])
      codes = TwoFactor.transaction do
        @two_factor.enable!
        BackupCode.regenerate!(current_user)
      end
      audit "account.two_factor.enable", "user", current_user.id
      redirect_to account_two_factor_path, notice: t(".enabled"), flash: { backup_codes: codes }, status: :see_other
    end

    def backup_codes
      current_user.verify_password!(params[:current_password])
      raise TwoFactor::NotEnabled unless @two_factor&.enabled?
      codes = BackupCode.regenerate!(current_user)
      audit "account.two_factor.backup_codes", "user", current_user.id
      redirect_to account_two_factor_path, notice: t(".regenerated"), flash: { backup_codes: codes }, status: :see_other
    end

    # mode=disable is refused while the role requires 2FA; mode=reset wipes
    # it so the next sign-in sets it up again. Other sessions are signed out.
    def destroy
      disable = params[:mode] != "reset"
      raise TwoFactor::Required if disable && current_user.role.require_two_factor
      current_user.verify_password!(params[:current_password])
      User.transaction do
        @two_factor&.destroy!
        current_user.backup_codes.delete_all
        current_user.revoke_sessions!(except: Current.session_id)
      end
      audit "account.two_factor.#{disable ? 'disable' : 'reset'}", "user", current_user.id
      redirect_to account_two_factor_path, notice: t(disable ? ".disabled" : ".reset"), status: :see_other
    end

    private

    def set_two_factor
      @two_factor = current_user.two_factor
    end
  end
end
