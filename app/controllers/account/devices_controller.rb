module Account
  # Removes a push registration (the app re-registers when next opened).
  class DevicesController < ApplicationController
    def destroy
      current_user.devices.find(params[:id]).destroy!
      audit "account.device.remove", "device", params[:id]
      redirect_to account_sessions_path, notice: t(".removed"), status: :see_other
    end
  end
end
