require "rails_helper"

RSpec.describe "Account self-service" do
  let!(:user) { create_user("me@test.local", full_name: "Me") }

  before { sign_in user }

  it "updates the profile, language and picture" do
    get account_profile_path
    patch account_profile_path, params: { user: { full_name: "New Name", locale: "id", avatar: upload } }
    expect(user.reload).to have_attributes(full_name: "New Name", locale: "id")
    expect(user.avatar).to be_attached
    follow_redirect!
    expect(response.body).to include("Profil diperbarui").or include("New Name")
    delete avatar_account_profile_path
    expect(user.reload.avatar).not_to be_attached

    patch account_profile_path, params: { user: { full_name: "", avatar: upload(Rails.root.join("spec/fixtures/files/users.csv"), "text/csv") } }
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "changes the password, keeping this session and ending the others" do
    other = Session.start!(user, user_agent: "phone", ip: nil)
    patch account_password_path, params: { current_password: "wrong", password: "NewPassword1!", password_confirmation: "NewPassword1!" }
    expect(flash[:alert]).to be_present
    patch account_password_path, params: { current_password: AppHelpers::PASSWORD, password: "short", password_confirmation: "short" }
    expect(response).to have_http_status(:unprocessable_content)
    patch account_password_path, params: { current_password: AppHelpers::PASSWORD, password: "NewPassword1!", password_confirmation: "NewPassword1!" }
    expect(response).to redirect_to(account_profile_path)
    expect(other.reload.revoked_at).to be_present
    get account_profile_path
    expect(response).to have_http_status(:ok) # still signed in here
    expect(user.reload.password_matches?("NewPassword1!")).to be(true)
  end

  it "lists sessions and signs out one, the others, or this one" do
    phone = Session.start!(user, user_agent: "Mozilla/5.0 (iPhone) Safari", ip: "10.0.0.1")
    tablet = Session.start!(user, user_agent: "Mozilla/5.0 (iPad) Safari", ip: nil)
    get account_sessions_path
    expect(response.body).to include("iOS")
    delete account_session_path(phone)
    expect(phone.reload.revoked_at).to be_present
    delete others_account_sessions_path
    expect(tablet.reload.revoked_at).to be_present
    current = user.sessions.active.sole
    delete account_session_path(current)
    expect(response).to redirect_to(new_session_path)
    get account_profile_path
    expect(response).to redirect_to(new_session_path)
  end

  it "sets up 2FA, regenerates backup codes, then disables it with the password" do
    get account_two_factor_path
    post account_two_factor_path
    two_factor = user.reload.two_factor
    patch account_two_factor_path, params: { code: "000000" }
    expect(flash[:alert]).to be_present
    patch account_two_factor_path, params: { code: ROTP::TOTP.new(two_factor.secret).now }
    expect(two_factor.reload).to be_enabled
    expect(flash[:backup_codes].size).to eq(BackupCode::COUNT)

    post backup_codes_account_two_factor_path, params: { current_password: AppHelpers::PASSWORD }
    expect(flash[:backup_codes].size).to eq(BackupCode::COUNT)
    delete account_two_factor_path, params: { current_password: "wrong" }
    expect(user.reload.two_factor).to be_present
    delete account_two_factor_path, params: { current_password: AppHelpers::PASSWORD }
    expect(user.reload.two_factor).to be_nil
    expect(AuditLog.where(actor_id: user.id).pluck(:action)).to include("account.two_factor.enable", "account.two_factor.disable")
  end

  it "keeps a required 2FA from being disabled, but allows a reset" do
    user.role.update!(require_two_factor: true)
    TwoFactor.enroll!(user).enable!
    delete account_two_factor_path, params: { current_password: AppHelpers::PASSWORD }
    expect(flash[:alert]).to be_present
    delete account_two_factor_path, params: { current_password: AppHelpers::PASSWORD, mode: "reset" }
    expect(user.reload.two_factor).to be_nil
  end

  it "shows the forgot-password page when signed out" do
    delete session_path
    get new_password_path
    expect(response).to have_http_status(:ok)
  end
end
