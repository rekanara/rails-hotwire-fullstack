module Admin
  # Received provider callbacks; failed ones can be replayed.
  class WebhookEventsController < ApplicationController
    requires_permission "webhooks.manage"

    def index
      @page, @per = page_params
      events = WebhookEvent.all
      events = events.where(status: params[:status]) if params[:status].in?(WebhookEvent::STATUSES)
      @total = events.count
      @events = events.order(received_at: :desc, id: :desc).limit(@per).offset((@page - 1) * @per)
    end

    def replay
      event = WebhookEvent.find(params[:id])
      duplicate = event.replay!
      audit "webhook.replay", "webhook_event", event.id, after: { duplicate: }
      redirect_to admin_webhook_events_path, notice: t(".replayed"), status: :see_other
    rescue StandardError => e
      raise if e.is_a?(AppError)
      redirect_to admin_webhook_events_path, alert: t(".failed", error: e.message), status: :see_other
    end
  end
end
