# Payment provider callbacks: server to server, JSON, verified by signature
# (WebhookEvent), so no session, CSRF token or browser check applies.
class WebhooksController < ActionController::API
  SIGNATURE = /\A\h{128}\z/
  FIELDS = { "order_id" => [ 100, true ], "status_code" => [ 10, true ], "gross_amount" => [ 30, true ],
             "transaction_status" => [ 50, false ], "transaction_id" => [ 100, false ] }.freeze

  # Providers retry in bursts, so callbacks get their own bucket.
  rate_limit to: Rails.configuration.app.webhook_throttle_limit, within: 1.minute, name: "webhook",
             with: -> { render json: { error: { code: "TOO_MANY_REQUESTS" } }, status: :too_many_requests }

  rescue_from AppError do |e|
    render json: { error: { code: e.code, message: e.message, detail: e.detail }.compact }, status: e.status
  end

  def midtrans
    render json: { ok: true, duplicate: WebhookEvent.receive_midtrans(midtrans_payload) }
  end

  private

  # The untrusted body: a JSON object of bounded strings.
  def midtrans_payload
    body = JSON.parse(request.raw_post)
    raise AppError::Validation, "body: expected an object" unless body.is_a?(Hash)
    problems = body.filter_map { |key, value| "#{key}: expected string" unless value.is_a?(String) }
    problems += FIELDS.filter_map { |field, (max, required)| "#{field}: invalid" if (required && body[field].blank?) || body[field].to_s.size > max }
    problems << "signature_key: invalid" unless body["signature_key"].to_s.match?(SIGNATURE)
    raise AppError::Validation, problems.join("; ") if problems.any?
    body
  rescue JSON::ParserError
    raise AppError::Validation, "body: invalid JSON"
  end
end
