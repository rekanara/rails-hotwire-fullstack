require "rails_helper"

RSpec.describe "Web authentication" do
  let(:user) { create_user("jane@test.local") }

  def totp(user) = ROTP::TOTP.new(user.reload.two_factor.secret).now

  describe "sign in" do
    it "starts a session cookie and returns to the page asked for" do
      get notifications_path
      expect(response).to redirect_to(new_session_path)
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      expect(response).to redirect_to(notifications_url)
      expect(cookies[:session_id]).to be_present
      expect(user.sessions.active.count).to eq(1)
      expect(AuditLog.where(action: "auth.sign_in", entity_id: user.id)).to exist
    end

    it "refuses a wrong password, an unknown email and an inactive user alike" do
      post session_path, params: { email: user.email, password: "wrong-password" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email atau password salah")
      post session_path, params: { email: "nobody@test.local", password: "whatever1" }
      expect(response).to have_http_status(:unprocessable_content)
      user.update!(is_active: false)
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "is rate limited per IP" do
      exhaust_throttle("login")
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      expect(response).to redirect_to(root_path)
      expect(flash[:alert]).to include("Terlalu banyak")
    end

    it "redirects a signed-in user away from the form" do
      sign_in user
      get new_session_path
      expect(response).to redirect_to(root_path)
    end
  end

  describe "sign out and revocation" do
    it "revokes the session row" do
      sign_in user
      delete session_path
      expect(response).to redirect_to(new_session_path)
      expect(user.sessions.active).to be_empty
      get root_path
      expect(response).to redirect_to(new_session_path)
    end

    it "ends a browser session revoked elsewhere, or whose user was deactivated" do
      sign_in user
      user.revoke_sessions!
      get root_path
      expect(response).to redirect_to(new_session_path)

      sign_in user
      user.update!(is_active: false)
      get root_path
      expect(response).to redirect_to(new_session_path)
    end

    it "expires sessions after their lifetime" do
      sign_in user
      travel Policy::WEB_SESSION_TTL + 1.minute do
        get root_path
        expect(response).to redirect_to(new_session_path)
      end
    end
  end

  describe "two-factor" do
    it "makes a role that requires 2FA enrol at sign-in, then shows backup codes once" do
      user.role.update!(require_two_factor: true)
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      expect(response).to redirect_to(two_factor_challenge_path)
      get two_factor_challenge_path
      expect(response.body).to include("<svg").and include(user.reload.two_factor.secret.first(4))

      post two_factor_challenge_path, params: { code: "000000" }
      expect(response).to have_http_status(:unprocessable_content)

      post two_factor_challenge_path, params: { code: totp(user) }
      expect(response).to redirect_to(account_two_factor_path)
      follow_redirect!
      expect(response.body.scan(/\d{5}-\d{5}/).uniq.size).to eq(BackupCode::COUNT)
      expect(user.two_factor.reload).to be_enabled
      get account_two_factor_path
      expect(response.body).not_to match(/\d{5}-\d{5}/)
    end

    it "accepts a backup code once" do
      TwoFactor.enroll!(user).enable!
      codes = BackupCode.regenerate!(user)
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      post two_factor_challenge_path, params: { backup_code: codes.first }
      expect(response).to redirect_to(root_url)
      delete session_path

      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      post two_factor_challenge_path, params: { backup_code: codes.first }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "burns the challenge after too many wrong codes" do
      TwoFactor.enroll!(user).enable!
      post session_path, params: { email: user.email, password: AppHelpers::PASSWORD }
      Policy::MAX_CODE_ATTEMPTS.times { post two_factor_challenge_path, params: { code: "000000" } }
      post two_factor_challenge_path, params: { code: totp(user) }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "sends a visitor without a pending challenge back to sign in" do
      get two_factor_challenge_path
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "password reset" do
    it "mails a link that sets a new password and signs out every session" do
      sign_in user
      delete session_path
      Session.start!(user, user_agent: "other", ip: nil)
      post passwords_path, params: { email: user.email.upcase }
      expect(response).to redirect_to(new_session_path)
      expect(mails.last.to).to eq([ user.email ])
      expect(mails.last.subject).to eq("Reset your password") # the user's language (en)
      token = token_from_mail

      get edit_password_path(token)
      expect(response).to have_http_status(:ok)
      put password_path(token), params: { password: "short", password_confirmation: "short" }
      expect(response).to have_http_status(:unprocessable_content)
      put password_path(token), params: { password: "NewPassword1!", password_confirmation: "NewPassword1!" }
      expect(response).to redirect_to(new_session_path)
      expect(user.reload.password_matches?("NewPassword1!")).to be(true)
      expect(user.sessions.active).to be_empty

      get edit_password_path(token)
      expect(response).to redirect_to(new_password_path)
    end

    it "answers the same for unknown emails and sends nothing" do
      post passwords_path, params: { email: "nobody@test.local" }
      expect(response).to redirect_to(new_session_path)
      expect(mails).to be_empty
    end
  end

  describe "invitation" do
    it "lets the invited user set a name and password" do
      invited = User.create_by_admin!(email: "new@test.local", full_name: "New", role_id: user.role_id)
      token = token_from_mail
      get invitation_path(token)
      expect(response.body).to include("new@test.local")
      patch invitation_path(token), params: { full_name: "New Person", password: "Password123!", password_confirmation: "nope" }
      expect(response).to have_http_status(:unprocessable_content)
      patch invitation_path(token), params: { full_name: "New Person", password: "Password123!", password_confirmation: "Password123!" }
      expect(response).to redirect_to(new_session_path)
      expect(invited.reload).to have_attributes(full_name: "New Person", email_verified_at: be_present)
      get invitation_path(token)
      expect(response).to redirect_to(new_session_path)
    end
  end

  describe "email verification" do
    it "mails a link whose page confirms with a button" do
      user.update!(email_verified_at: nil)
      sign_in user
      post email_verifications_path
      token = token_from_mail
      get email_verification_path(token)
      expect(user.reload.email_verified_at).to be_nil # GET never consumes
      patch email_verification_path(token)
      expect(response).to redirect_to(account_profile_path)
      expect(user.reload.email_verified_at).to be_present
    end
  end

  describe "language" do
    it "follows the user's choice, else the cookie or Accept-Language" do
      get new_session_path, headers: { "Accept-Language" => "en-US,en;q=0.9" }
      expect(response.body).to include("Sign in")
      patch locale_path, params: { locale: "id" }
      get new_session_path, headers: { "Accept-Language" => "en" }
      expect(response.body).to include("Masuk")

      sign_in user
      patch locale_path, params: { locale: "id" }
      expect(user.reload.locale).to eq("id")
      patch locale_path, params: { locale: "fr" }
      expect(response).to have_http_status(:bad_request)
    end
  end
end
