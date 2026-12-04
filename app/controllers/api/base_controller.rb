module Api
  # Base of the JSON API (/api/v1). Every answer goes through the envelope
  # (Api::Envelope), success or error. Shares only Authorization (and the
  # domain models) with the web; nothing outside app/**/api depends on it.
  class BaseController < ActionController::API
    include ActionController::Cookies
    include ActiveStorage::SetCurrent # signed storage URLs need the host
    include ErrorHandling
    include ParamValidation
    include Throttling
    include Authentication
    include ::Authorization

    wrap_parameters false
    before_action :set_request_context
    # API messages (validation details) are English, like the contract.
    around_action { |_, action| I18n.with_locale(:en, &action) }

    # The catch-all route: unknown paths answer the 404 envelope.
    def route_not_found = raise(AppError::NotFound)

    private

    def set_request_context
      Current.ip_address = client_ip
      Current.user_agent = request.user_agent
    end

    # `render_ok user` or `render_ok id: user.id` (keywords become the data hash).
    def render_ok(*data, **fields) = render_envelope(200, data.empty? ? fields : data.first)
    def render_created(*data, **fields) = render_envelope(201, data.empty? ? fields : data.first)
    def render_envelope(code, data) = render(json: Envelope.success(code, data), status: code)

    def render_page(rows, total:, page:, limit:, **extra)
      render json: Envelope.success(200, rows, Envelope.page_meta(total, page, limit, **extra))
    end

    # Downloads go out raw, outside the envelope.
    def send_download(body, filename:, type:)
      send_data body, filename: filename.delete('"'), type:, disposition: "attachment"
    end

    def client_ip = Rails.configuration.app.trust_proxy ? request.remote_ip : request.remote_addr
  end
end
