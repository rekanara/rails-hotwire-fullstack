require "rails_helper"

RSpec.describe "Audit log, settings and system status", type: :system do
  let!(:admin) { create_admin("admin@test.local", full_name: "Admin") }

  before do
    AuditLog.create!(action: "role.create", entity_type: "role", entity_id: "ent-r1", created_at: Time.current)
    sign_in_as admin
  end

  it "filters the audit log in its frame" do
    visit admin_audit_logs_path
    expect(page).to have_text("ent-r1")
    select "role", from: "Entity"
    within("turbo-frame#audit_logs") { expect(page).to have_no_text("auth.sign_in") }
    expect(page).to have_current_path(/entity_type=role/)
    expect(page).to have_text("ent-r1")
  end

  it "rebrands the app" do
    visit admin_settings_path
    fill_in "App name", with: "Acme Ops"
    attach_file "Logo", AppHelpers::PNG
    click_button "Save"
    expect(page).to have_text("Settings saved.")
    expect(page).to have_css("img[alt='Logo']")
    expect(page).to have_title(/Acme Ops/)
  end

  it "runs the cleanup after confirming" do
    visit admin_system_path
    expect(page).to have_css("#check-database", text: "Up")
    accept_confirm { click_button "Run cleanup now" }
    expect(page).to have_text("Cleanup finished")
  end
end
