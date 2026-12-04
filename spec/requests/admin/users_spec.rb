require "rails_helper"

RSpec.describe "Admin users" do
  let!(:admin) { create_admin }
  let(:editor) { Role.create!(name: "Editor") }

  before { sign_in admin }

  it "needs users.manage" do
    delete session_path
    sign_in create_user("plain@test.local")
    get admin_users_path
    expect(response).to have_http_status(:forbidden)
    post bulk_admin_users_path, params: { ids: [ admin.id ], bulk_action: "delete" }
    expect(response).to have_http_status(:forbidden)
    expect(admin.reload).not_to be_deleted
  end

  describe "index" do
    before do
      create_user("alice@test.local", role: editor, full_name: "Alice")
      create_user("bob@test.local", role: editor, full_name: "Bob", is_active: false)
      User.create_by_admin!(email: "invitee@test.local", full_name: "Invitee", role_id: editor.id)
      create_user("gone@test.local", role: editor).soft_delete!(admin.id)
    end

    it "filters, searches, sorts and paginates" do
      get admin_users_path(q: "ali")
      expect(response.body).to include("alice@test.local")
      expect(response.body).not_to include("bob@test.local")
      get admin_users_path(status: "inactive")
      expect(response.body).to include("bob@test.local")
      expect(response.body).not_to include("alice@test.local")
      get admin_users_path(status: "invited")
      expect(response.body).to include("invitee@test.local")
      get admin_users_path(status: "deleted")
      expect(response.body).to include("gone@test.local")
      expect(response.body).not_to include("alice@test.local")
      get admin_users_path(role_id: editor.id, sort: "email", order: "asc")
      expect(response.body.index("alice@test.local")).to be < response.body.index("bob@test.local")
      get admin_users_path(per: 10, page: 2)
      expect(response).to have_http_status(:ok)
    end

    it "exports the current filter as CSV and XLSX" do
      get export_admin_users_path(format: :csv, q: "ali")
      expect(response.media_type).to eq("text/csv")
      expect(response.body).to include("alice@test.local")
      expect(response.body).not_to include("bob@test.local")
      get export_admin_users_path(format: :xlsx)
      expect(response.body[0, 2]).to eq("PK")
      expect(AuditLog.where(action: "user.export").count).to eq(2)
    end
  end

  describe "create" do
    it "invites a user without a password, in their language" do
      post admin_users_path, params: { user: { email: "New@Test.local", full_name: "New", role_id: editor.id, locale: "id" } }
      user = User.find_by!(email: "new@test.local")
      expect(user).to be_invited
      expect(response).to redirect_to(admin_user_path(user))
      expect(mails.last.subject).to eq("Anda diundang ke Rekanara")
      expect(AuditLog.where(action: "user.create", entity_id: user.id)).to exist
    end

    it "creates an active user with a password" do
      post admin_users_path, params: { user: { email: "pw@test.local", full_name: "Pw", role_id: editor.id, password: "Password123!" } }
      expect(User.find_by!(email: "pw@test.local").can_authenticate?).to be(true)
      expect(mails).to be_empty
    end

    it "answers a Turbo request with a refresh stream (the modal closes)" do
      post admin_users_path, params: { user: { email: "ts@test.local", full_name: "Ts", role_id: editor.id } }, as: :turbo_stream
      expect(response.body).to include('action="refresh"')
    end

    it "re-renders the modal with errors" do
      post admin_users_path, params: { user: { email: admin.email, full_name: "Dup", role_id: editor.id } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Email already in use")
      post admin_users_path, params: { user: { email: "x@test.local", full_name: "", role_id: editor.id } }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "update, delete, restore, invite" do
    let!(:user) { create_user("u@test.local", role: editor) }

    it "changes the role and signs the user out" do
      Session.start!(user, user_agent: "x", ip: nil)
      get edit_admin_user_path(user)
      patch admin_user_path(user), params: { user: { full_name: "Renamed", role_id: admin.role_id, is_active: "1" } }
      expect(response).to redirect_to(admin_user_path(user))
      expect(user.reload).to have_attributes(full_name: "Renamed", role_id: admin.role_id)
      expect(user.sessions.active).to be_empty
    end

    it "refuses to deactivate yourself" do
      patch admin_user_path(admin), params: { user: { full_name: "Me", is_active: "0" } }
      expect(flash[:alert]).to be_present
      expect(admin.reload.is_active).to be(true)
    end

    it "soft deletes and restores" do
      delete admin_user_path(user)
      expect(user.reload).to be_deleted
      post restore_admin_user_path(user)
      expect(user.reload).not_to be_deleted
    end

    it "resends an invite only to invited users" do
      post invite_admin_user_path(user)
      expect(flash[:alert]).to be_present
      invited = User.create_by_admin!(email: "i@test.local", full_name: "I", role_id: editor.id)
      mails.clear
      post invite_admin_user_path(invited)
      expect(mails.size).to eq(1)
    end

    it "shows the user with their activity" do
      get admin_user_path(user)
      expect(response.body).to include("u@test.local")
    end
  end

  describe "bulk" do
    it "applies the action and reports refusals" do
      a = create_user("a@test.local", role: editor)
      b = create_user("b@test.local", role: editor)
      post bulk_admin_users_path, params: { ids: [ a.id, b.id, admin.id ], bulk_action: "deactivate" }
      expect([ a.reload.is_active, b.reload.is_active, admin.reload.is_active ]).to eq([ false, false, true ])
      expect(flash[:notice]).to include("2")
      expect(flash[:alert]).to include(admin.email)
      post bulk_admin_users_path, params: { ids: [ a.id ], bulk_action: "nuke" }
      expect(flash[:alert]).to be_present
    end
  end

  describe "import" do
    before { editor }

    it "previews the rows, then imports the valid ones" do
      get import_admin_users_path
      get import_template_admin_users_path
      expect(response.body).to include("email,fullName,role")
      csv = Rails.root.join("spec/fixtures/files/users.csv")
      post import_admin_users_path, params: { file: upload(csv, "text/csv") }
      expect(response.body).to include("jane@example.com").and include("bad-email")
      expect(User.where(email: "jane@example.com")).not_to exist
      post import_confirm_admin_users_path, params: { csv: File.read(csv) }
      expect(User.find_by!(email: "jane@example.com")).to be_invited
      expect(flash[:notice]).to include("1")
      expect(flash[:alert]).to include("3")
    end

    it "rejects a file without the header" do
      post import_admin_users_path, params: { file: upload(AppHelpers::PNG, "text/csv") }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end
end
