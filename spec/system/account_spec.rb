require "rails_helper"

RSpec.describe "Account", type: :system do
  let!(:user) { create_user("me@test.local", full_name: "Me") }

  before { sign_in_as user }

  it "turns on 2FA from the account page and shows the backup codes once" do
    visit account_two_factor_path
    click_button "Set up two-factor authentication"
    expect(page).to have_css("[role=img] svg", visible: :all) # the QR code
    fill_in "Authentication code", with: ROTP::TOTP.new(user.reload.two_factor.secret).now
    click_button "Turn on"
    expect(page).to have_text("Two-factor authentication is on.")
    expect(page).to have_css("#backup-codes li", count: BackupCode::COUNT)
    visit account_two_factor_path
    expect(page).to have_no_css("#backup-codes")
  end

  it "signs out another session and switches the interface language" do
    Session.start!(user, user_agent: "Mozilla/5.0 (iPhone) Safari", ip: "10.0.0.1")
    visit account_sessions_path
    expect(page).to have_text("This browser")
    accept_confirm { click_button "Sign out all other sessions" }
    expect(page).to have_no_text("iOS")

    visit account_profile_path
    select "Bahasa Indonesia", from: "Language"
    click_button "Save"
    expect(page).to have_text("Akun saya")
  end
end

RSpec.describe "Live notifications and navigation", type: :system do
  let!(:user) { create_user("me@test.local", full_name: "Me") }

  it "marks notifications read from the inbox and the bell" do
    Notifier.notify([ user.id ], kind: "info", title: "First", body: "One", dedupe_key: "a")
    Notifier.notify([ user.id ], kind: "info", title: "Second", body: "Two", dedupe_key: "b")
    sign_in_as user
    expect(page).to have_css("#notification_badge", text: "2")
    visit notifications_path
    within("##{ActionView::RecordIdentifier.dom_id(user.notifications.find_by!(dedupe_key: 'a'))}") { click_button "Mark read" }
    expect(page).to have_css("#notification_badge", text: "1")
    click_button "Notifications"
    within("#notification-menu") { click_button "Mark all as read" }
    expect(page).to have_text("All notifications marked as read.")
    expect(page).to have_no_css("#notification_badge span")
  end

  it "opens the sidebar on a phone-sized screen" do
    page.driver.browser.resize(width: 390, height: 844)
    sign_in_as user
    expect(page).to have_no_link("Notifications", href: notifications_path) # closed: out of reach
    click_button "Open menu"
    within("#sidebar") { click_link "Notifications" }
    expect(page).to have_current_path(notifications_path)
  ensure
    page.driver.browser.resize(width: 1400, height: 1000)
  end
end

RSpec.describe "Email links", type: :system do
  it "accepts an invitation and signs in with the new password" do
    role = Role.create!(name: "Staff")
    invited = User.create_by_admin!(email: "new@test.local", full_name: "New", role_id: role.id, locale: "en")
    visit URI(link_from_mail).path
    expect(page).to have_text("Set up the account for new@test.local")
    fill_in "Full name", with: "New Person"
    fill_in "New password", with: "Password123!"
    fill_in "Confirm new password", with: "Password123!"
    click_button "Activate account"
    expect(page).to have_text("Your account is active.")
    sign_in_as invited
  end

  it "resets a forgotten password through the emailed link" do
    user = create_user("me@test.local")
    visit new_session_path
    click_link "Forgot password?"
    fill_in "Email", with: user.email
    click_button "Send reset link"
    expect(page).to have_text("a reset link is on its way")
    visit URI(link_from_mail).path
    fill_in "New password", with: "BrandNew123!"
    fill_in "Confirm new password", with: "BrandNew123!"
    click_button "Save password"
    sign_in_as user, password: "BrandNew123!"
  end
end

RSpec.describe "Roles and import", type: :system do
  let!(:admin) { create_admin("admin@test.local", full_name: "Admin") }

  before { sign_in_as admin }

  it "grants a permission in the role matrix" do
    role = Role.create!(name: "Auditor")
    visit admin_role_path(role)
    select "Own records only", from: "grant_audit_view"
    click_button "Save permissions"
    expect(page).to have_text("Permissions saved.")
    expect(role.reload.grant_for("audit.view").scope).to eq("self")
  end

  it "previews a CSV and imports the valid rows" do
    Role.create!(name: "Editor")
    visit admin_users_path
    click_link "Import"
    attach_file "CSV file", Rails.root.join("spec/fixtures/files/users.csv")
    click_button "Preview"
    expect(page).to have_text("Import preview")
    expect(page).to have_text("bad-email")
    click_button "Import 1 user"
    expect(page).to have_text("jane@example.com")
  end
end
