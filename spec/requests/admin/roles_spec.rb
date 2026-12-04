require "rails_helper"

RSpec.describe "Admin roles and permissions" do
  let!(:admin) { create_admin }
  let(:system_role) { Role.create!(name: "System", is_system: true) }

  before { sign_in admin }

  it "lists, creates, renames and deletes roles" do
    get new_admin_role_path
    post admin_roles_path, params: { role: { name: "Support", description: "Helpdesk", require_two_factor: "1" } }
    role = Role.find_by!(name: "Support")
    expect(response).to redirect_to(admin_role_path(role))
    expect(role.require_two_factor).to be(true)

    post admin_roles_path, params: { role: { name: "Support" } }
    expect(response).to have_http_status(:unprocessable_content)

    get admin_roles_path(q: "supp")
    expect(response.body).to include("Support")
    get edit_admin_role_path(role)
    patch admin_role_path(role), params: { role: { name: "Helpdesk" } }
    expect(role.reload.name).to eq("Helpdesk")
    patch admin_role_path(role), params: { role: { name: "" } }
    expect(response).to have_http_status(:unprocessable_content)

    delete admin_role_path(role)
    expect(Role.exists?(role.id)).to be(false)
  end

  it "keeps system roles and roles in use" do
    patch admin_role_path(system_role), params: { role: { name: "Other" } }
    expect(response).to have_http_status(:unprocessable_content)
    delete admin_role_path(system_role)
    expect(flash[:alert]).to be_present
    delete admin_role_path(admin.role)
    expect(Role.exists?(admin.role_id)).to be(true)
    patch admin_role_permissions_path(system_role), params: { grants: {} }
    expect(flash[:alert]).to be_present
  end

  it "saves the permission matrix and refreshes the grant cache" do
    role = Role.create!(name: "Reader")
    Role.grants_for(role.id)
    patch admin_role_permissions_path(role), params: { grants: { "audit.view" => "self", "users.manage" => "", "announcements.view" => "all" } }
    expect(response).to redirect_to(admin_role_path(role))
    expect(Role.grants_for(role.id)).to contain_exactly(
      { resource: "announcements", action: "view", scope: "all" }, { resource: "audit", action: "view", scope: "self" }
    )
    patch admin_role_permissions_path(role), params: { grants: { "nope.nope" => "all" } }
    expect(flash[:alert]).to be_present
    get admin_role_path(role)
    expect(response.body).to include("audit.view")
  end

  it "never strips the last holder of users.manage" do
    patch admin_role_permissions_path(admin.role), params: { grants: { "audit.view" => "all" } }
    expect(flash[:alert]).to be_present
    expect(admin.role.reload.role_permissions.map(&:key)).to include("users.manage")
  end

  it "shows the permission catalog with its holders" do
    get admin_permissions_path
    expect(response.body).to include("users.manage").and include(admin.role.name)
  end
end
