module Api
  module V1
    # Admin status page and on-demand maintenance.
    class SystemController < Api::BaseController
      requires_permission "settings.manage"

      def status
        checks = SystemHealth.checks
        app = Rails.configuration.app
        render_ok(
          version: app.version, environment: Rails.env, uptimeSeconds: SystemHealth.uptime_seconds,
          checks:, queue: SystemHealth.queue_stats,
          integrations: SystemHealth.integrations
        )
      end

      def cleanup = render_created(Maintenance.cleanup)
    end
  end
end
