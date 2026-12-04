module Admin
  # The audit trail with filters and CSV export. A role granted audit.view at
  # "self" scope sees only its own entries.
  class AuditLogsController < ApplicationController
    requires_permission "audit.view"

    def index
      logs = scoped(AuditLog.filtered(filters), :actor_id)
      respond_to do |format|
        format.html do
          @page, @per = page_params(default_per: 25)
          @total = logs.count
          @logs = logs.includes(:actor).limit(@per).offset((@page - 1) * @per)
          @entity_types = scoped(AuditLog.all, :actor_id).entity_types
        end
        format.csv do
          audit "audit.export", "audit", "", after: filters.compact
          send_data AuditLog.csv(logs), filename: "audit-#{Time.current.to_date.iso8601}.csv", type: "text/csv; charset=utf-8"
        end
      end
    end

    private

    def filters
      @filters ||= {
        actor_id: (actor_id if params[:actor].present?),
        entity_type: params[:entity_type].presence&.first(50),
        entity_id: params[:entity_id].presence&.first(100),
        action: params[:q].presence&.first(100),
        from: date(:from), to: date(:to)&.+(1.day) # `to` includes the whole day
      }
    end

    # The actor filter takes an email.
    def actor_id = User.find_by(email: params[:actor].to_s.strip.downcase)&.id || SecureRandom.uuid

    def date(name)
      Date.iso8601(params[name].to_s).in_time_zone if params[name].present?
    rescue Date::Error
      nil
    end
  end
end
