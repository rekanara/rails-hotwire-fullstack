require "rails_helper"

RSpec.describe "Signing in", type: :system do
  let(:user) { create_user("jane@test.local", [ perm("announcements.view") ], full_name: "Jane") }

  it "signs in, shows the dashboard and signs out from the user menu" do
    sign_in_as user
    expect(page).to have_css("h1", text: "Hello, Jane")
    click_button "Jane"
    click_button "Sign out"
    expect(page).to have_text("You have been signed out.")
    expect(page).to have_current_path(new_session_path)
  end

  it "shows the error for a wrong password" do
    visit new_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: "wrong-password"
    click_button "Sign in"
    expect(page).to have_css("[role=alert]", text: "Email or password is incorrect")
  end

  it "enrols 2FA at sign-in when the role requires it, then shows backup codes" do
    user.role.update!(require_two_factor: true)
    visit new_session_path
    fill_in "Email", with: user.email
    fill_in "Password", with: AppHelpers::PASSWORD
    click_button "Sign in"
    expect(page).to have_css("[aria-label='QR code for your authenticator app'] svg")
    fill_in "Authentication code", with: ROTP::TOTP.new(user.reload.two_factor.secret).now
    click_button "Verify"
    expect(page).to have_text("Your backup codes")
    expect(page).to have_css("#backup-codes li", count: BackupCode::COUNT)
  end

  it "switches the language before and after signing in" do
    visit new_session_path
    click_button "Bahasa Indonesia"
    expect(page).to have_button("Masuk")
    fill_in "Email", with: user.email
    fill_in "Password", with: AppHelpers::PASSWORD
    click_button "Masuk"
    # The account keeps its own language, and so does the flash.
    expect(page).to have_text("Signed in.")
    expect(user.reload.locale).to eq("en")
  end
end
