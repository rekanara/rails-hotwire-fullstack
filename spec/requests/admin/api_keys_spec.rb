require "rails_helper"

RSpec.describe "Admin API keys" do
  before { sign_in create_admin }

  it "shows the secret once, renames, disables and deletes" do
    get new_admin_api_key_path
    post admin_api_keys_path, params: { api_key: { name: "Billing" } }
    key = ApiKey.find_by!(name: "Billing")
    secret = response.body[/rk_[A-Za-z0-9_-]+/]
    expect(ApiKey.authenticate(secret)).to eq(key)
    get admin_api_keys_path
    expect(response.body).to include(key.prefix).and(satisfy { !it.include?(secret) })

    post admin_api_keys_path, params: { api_key: { name: " " } }
    expect(response).to have_http_status(:unprocessable_content)

    get edit_admin_api_key_path(key)
    patch admin_api_key_path(key), params: { api_key: { name: "Billing v2", is_active: "0" } }
    expect(key.reload).to have_attributes(name: "Billing v2", is_active: false)
    expect(ApiKey.authenticate(secret)).to be_nil
    delete admin_api_key_path(key)
    expect(ApiKey.count).to eq(0)
    expect(AuditLog.where(entity_id: key.id).pluck(:action)).to contain_exactly("api_key.create", "api_key.update", "api_key.delete")
    expect(AuditLog.where(entity_id: key.id).to_json).not_to include(secret)
  end

  it "needs apiKeys.manage" do
    delete session_path
    sign_in create_user("plain@test.local")
    get admin_api_keys_path
    expect(response).to have_http_status(:forbidden)
  end
end
