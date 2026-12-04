require "rails_helper"

RSpec.describe "Admin audit log, settings and system" do
  let!(:admin) { create_admin }

  before { sign_in admin }

  describe "audit log" do
    before do
      AuditLog.create!(action: "user.update", entity_type: "user", entity_id: "ent-u1", actor: admin, created_at: 2.days.ago, after: { "a" => 1 })
      AuditLog.create!(action: "role.create", entity_type: "role", entity_id: "ent-r1", created_at: Time.current)
    end

    it "filters by action, entity, actor and date" do
      get admin_audit_logs_path(q: "user.upd")
      expect(response.body).to include("user.update")
      expect(response.body).not_to include("role.create")
      get admin_audit_logs_path(entity_type: "role")
      expect(response.body).to include("role.create").and include("ent-r1")
      get admin_audit_logs_path(actor: admin.email)
      expect(response.body).to include("ent-u1")
      expect(response.body).not_to include("ent-r1")
      get admin_audit_logs_path(from: Date.current.iso8601, to: "bogus")
      expect(response.body).to include("ent-r1")
      expect(response.body).not_to include("ent-u1")
    end

    it "exports the filtered entries and audits the export" do
      get admin_audit_logs_path(format: :csv, entity_type: "user")
      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include("user.update")
      expect(response.body).not_to include("role.create")
      expect(AuditLog.where(action: "audit.export")).to exist
    end

    it "shows only your own entries at self scope" do
      delete session_path
      viewer = create_user("viewer@test.local", [ perm("audit.view") ], scope: "self")
      sign_in viewer
      get admin_audit_logs_path
      expect(response.body).not_to include("ent-u1")
      expect(response.body).to include("auth.sign_in")
    end
  end

  describe "settings" do
    it "saves the document and the logo, then removes the logo" do
      get admin_settings_path
      patch admin_settings_path, params: { settings: { app_name: " Acme ", currency: "usd", timezone: "Asia/Jakarta",
                                                       maintenance_retention_days: 30, logo: upload } }
      expect(response).to redirect_to(admin_settings_path)
      expect(AppSetting.current).to have_attributes(app_name: "Acme", currency: "USD", maintenance_retention_days: 30)
      expect(AppSetting.instance.logo).to be_attached
      expect(AuditLog.where(action: "settings.update")).to exist
      get admin_settings_path
      expect(response.body).to include("Acme")
      patch admin_settings_path, params: { settings: { app_name: "Acme", currency: "USD", timezone: "Asia/Jakarta",
                                                       maintenance_retention_days: 30, remove_logo: "1" } }
      expect(AppSetting.instance.logo).not_to be_attached
    end

    it "re-renders with errors" do
      patch admin_settings_path, params: { settings: { app_name: "", currency: "IDR", timezone: "Asia/Jakarta", maintenance_retention_days: 1 } }
      expect(response).to have_http_status(:unprocessable_content)
      patch admin_settings_path, params: { settings: { app_name: "Ok", currency: "IDR", timezone: "Asia/Jakarta",
                                                       maintenance_retention_days: 90, logo: upload(Rails.root.join("spec/fixtures/files/users.csv"), "text/csv") } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("must be a JPEG")
      expect(AppSetting.instance.logo).not_to be_attached
    end
  end

  describe "system" do
    it "shows the checks and runs the cleanup" do
      get admin_system_path
      expect(response.body).to include("check-database").and include("Up")
      UserToken.issue_link!(admin, UserToken::EMAIL_VERIFY, -1.year)
      post cleanup_admin_system_path
      expect(response).to redirect_to(admin_system_path)
      expect(flash[:notice]).to include("Cleanup finished")
      expect(AuditLog.where(action: "system.cleanup")).to exist
    end

    it "keeps Mission Control, system and settings behind settings.manage" do
      delete session_path
      sign_in create_user("plain@test.local")
      get admin_system_path
      expect(response).to have_http_status(:forbidden)
      get admin_settings_path
      expect(response).to have_http_status(:forbidden)
      get "/admin/jobs"
      expect(response).to redirect_to("/")
    end
  end
end
