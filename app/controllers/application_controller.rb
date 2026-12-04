# Base for every HTML page. The JSON API has its own base (Api::BaseController)
# and shares only Authorization with it.
class ApplicationController < ActionController::Base
  include Authentication
  include Authorization
  include Localization

  default_form_builder AppFormBuilder
  allow_browser versions: :modern
  stale_when_importmap_changes

  before_action :set_request_context
  # A loose per-IP ceiling for every page; credential endpoints add their own.
  rate_limit to: Rails.configuration.app.throttle_limit, within: 1.minute, name: "global", with: -> { too_many_requests }

  rescue_from AppError, with: :render_app_error
  rescue_from ActiveRecord::RecordNotFound, with: -> { render_app_error(AppError::RecordNotFound.new) }

  private

  def set_request_context
    Current.ip_address = request.remote_ip
    Current.user_agent = request.user_agent
  end

  # Pages, missing records and missing permissions answer with an error
  # page; a refused form post goes back with the message.
  def render_app_error(error)
    if read_request? || error.status == 404 || error.is_a?(Role::PermissionNotGranted) || error.is_a?(AppError::NotAuthenticated)
      render "errors/show", status: error.status, locals: { error: }, layout: authenticated? ? "application" : "auth"
    else
      redirect_back_or_to root_path, alert: error.translated, status: :see_other
    end
  end

  def too_many_requests
    message = t("errors.codes.TOO_MANY_REQUESTS")
    return render(plain: message, status: :too_many_requests) if read_request?
    redirect_back_or_to root_path, alert: message, status: :see_other
  end

  def read_request? = request.get? || request.head?

  # page (>= 1) and per page (10-100) from the query string.
  def page_params(default_per: 20)
    page = params[:page].to_i.clamp(1, 100_000)
    per = (params[:per].presence || default_per).to_i.clamp(10, 100)
    [ page, per ]
  end

  # After a successful modal form: Turbo gets a refresh stream (the page
  # morphs, the dialog disappears, the flash shows); plain HTML a redirect.
  def saved(location, notice)
    respond_to do |format|
      format.turbo_stream do
        flash[:notice] = notice
        render turbo_stream: turbo_stream.refresh(request_id: nil)
      end
      format.html { redirect_to location, notice:, status: :see_other }
    end
  end

  def audit(action, entity_type, id, before: nil, after: nil) = AuditLog.record(action, entity_type, id, before:, after:)
end
