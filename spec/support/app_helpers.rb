# Small helpers instead of factories: users with a role and grants, sign-in
# for request and system specs, uploads and mail tokens.
module AppHelpers
  PASSWORD = "Password123!"
  ALL = Policy::PERMISSIONS
  PNG = Rails.root.join("spec/fixtures/files/pixel.png")

  # A role "role-<email>" holding `perms` at `scope`, plus an active user in it.
  def create_user(email = "user#{SecureRandom.hex(3)}@test.local", perms = [], scope: "all", role: nil, **attrs)
    role ||= Role.create!(name: "role-#{email}").tap do |r|
      perms.each { r.role_permissions.create!(it.merge(scope:)) }
    end
    User.create!(email:, full_name: attrs.delete(:full_name) || "Test User", role:, password: PASSWORD,
                 email_verified_at: Time.current, locale: "en", **attrs)
  end

  def create_admin(email = "admin@test.local", **) = create_user(email, ALL, **)

  def perm(key) = key.split(".").then { |r, a| { resource: r, action: a } }

  # Request specs: signs in through the real form.
  def sign_in(user, password: PASSWORD)
    post session_path, params: { email: user.email, password: }
    expect(response).to redirect_to(root_url), "sign-in failed: #{flash[:alert]}"
    user
  end

  def mails = ActionMailer::Base.deliveries
  def last_mail_text = mails.last.text_part.decoded
  def link_from_mail = last_mail_text[%r{https?://\S+}]
  def token_from_mail = link_from_mail[%r{/(?:passwords|invitations|email_verifications)/([^/\s]+)}, 1]

  def upload(path = PNG, type = "image/png") = Rack::Test::UploadedFile.new(path, type)

  # Fills the rate-limit counter so the next request in `scope` is over the limit.
  def exhaust_throttle(scope, limit = Rails.configuration.app.login_throttle_limit, ip: "127.0.0.1")
    Rails.cache.write("rate-limit:#{scope}:#{ip}", limit, raw: true)
  end
end
