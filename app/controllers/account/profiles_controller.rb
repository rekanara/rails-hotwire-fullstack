module Account
  # Name, language and picture; the page also hosts the password, email
  # verification and push-notification cards.
  class ProfilesController < ApplicationController
    def show
      @user = current_user
    end

    def update
      @user = current_user
      @user.assign_attributes(profile_params)
      if @user.save
        audit "account.profile.update", "user", @user.id, after: profile_params.except(:avatar).merge(avatar: profile_params.key?(:avatar))
        redirect_to account_profile_path, notice: t(".updated")
      else
        render :show, status: :unprocessable_content
      end
    end

    def destroy_avatar
      current_user.avatar.purge_later
      audit "account.avatar.remove", "user", current_user.id
      redirect_to account_profile_path, notice: t(".removed"), status: :see_other
    end

    private

    def profile_params = params.expect(user: %i[full_name locale avatar notification_push_enabled])
  end
end
