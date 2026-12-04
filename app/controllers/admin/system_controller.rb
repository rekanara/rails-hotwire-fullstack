module Admin
  # Health of the app's dependencies, job queue numbers, enabled
  # integrations, and an on-demand run of the daily cleanup.
  class SystemController < ApplicationController
    requires_permission "settings.manage"

    def show
      @checks = SystemHealth.checks
      @queue = SystemHealth.queue_stats
      @integrations = SystemHealth.integrations
    end

    def cleanup
      result = Maintenance.cleanup
      audit "system.cleanup", "system", "", after: result
      message = result[:ran] ? t(".done", count: result[:deleted].values.sum) : t(".busy")
      redirect_to admin_system_path, notice: message, status: :see_other
    end
  end
end
