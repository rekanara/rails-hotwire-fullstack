module Account
  # Changes the password after checking the current one; every other
  # session (browsers and mobile apps) is signed out.
  class PasswordsController < ApplicationController
    include LoginThrottle
    throttle_logins

    def update
      @user = current_user
      @user.verify_password!(params[:current_password])
      @user.change_password!(params[:password], confirmation: params[:password_confirmation], except: Current.session_id)
      audit "account.password.change", "user", @user.id
      redirect_to account_profile_path, notice: t(".updated"), status: :see_other
    rescue ActiveRecord::RecordInvalid
      render "account/profiles/show", status: :unprocessable_content
    end
  end
end
