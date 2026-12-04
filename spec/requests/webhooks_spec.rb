require "rails_helper"

RSpec.describe "Midtrans webhooks" do
  let(:key) { "SB-Mid-server-test" }
  let(:payload) do
    base = { "order_id" => "ORD-1", "status_code" => "200", "gross_amount" => "10000.00",
             "transaction_status" => "settlement", "transaction_id" => "tx-1" }
    base.merge("signature_key" => OpenSSL::Digest::SHA512.hexdigest("ORD-1200#{base["gross_amount"]}#{key}"))
  end

  def deliver(body) = post("/webhooks/midtrans", params: body.to_json, headers: { "CONTENT_TYPE" => "application/json" })

  before { allow(Rails.configuration).to receive(:app).and_return(Rails.configuration.app.with(midtrans_server_key: key)) }

  it "stores a verified event once and answers duplicates" do
    deliver(payload)
    expect(response.parsed_body).to eq("ok" => true, "duplicate" => false)
    deliver(payload)
    expect(response.parsed_body["duplicate"]).to be(true)
    expect(WebhookEvent.sole).to have_attributes(status: "processed", event_type: "settlement")
  end

  it "rejects a bad signature, malformed bodies and a missing key" do
    deliver(payload.merge("signature_key" => "a" * 128))
    expect(response).to have_http_status(:unauthorized)
    deliver(payload.merge("order_id" => 5))
    expect(response.parsed_body.dig("error", "code")).to eq("VALIDATION_ERROR")
    post "/webhooks/midtrans", params: "nope", headers: { "CONTENT_TYPE" => "application/json" }
    expect(response).to have_http_status(:bad_request)
    allow(Rails.configuration).to receive(:app).and_return(Rails.configuration.app.with(midtrans_server_key: nil))
    deliver(payload)
    expect(response).to have_http_status(:service_unavailable)
    expect(WebhookEvent.count).to eq(0)
  end

  it "keeps a failing event for replay from the admin screen" do
    WebhookEvent.midtrans_handler = ->(_) { raise "ledger down" }
    expect { deliver(payload) }.to raise_error("ledger down") # a 500 in production makes Midtrans retry
    event = WebhookEvent.sole
    expect(event.status).to eq("failed")

    WebhookEvent.midtrans_handler = nil
    admin = create_admin
    sign_in admin
    get admin_webhook_events_path(status: "failed")
    expect(response.body).to include("ledger down").and include("ORD-1")
    post replay_admin_webhook_event_path(event)
    expect(event.reload.status).to eq("processed")
    expect(AuditLog.where(action: "webhook.replay")).to exist
    post replay_admin_webhook_event_path(event)
    expect(flash[:alert]).to be_present
  ensure
    WebhookEvent.midtrans_handler = nil
  end
end
