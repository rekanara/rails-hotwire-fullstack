require "rails_helper"

RSpec.describe "Managing users", type: :system do
  let!(:admin) { create_admin("admin@test.local", full_name: "Admin") }
  let!(:editor) { Role.create!(name: "Editor") }

  before do
    create_user("alice@test.local", role: editor, full_name: "Alice")
    create_user("bob@test.local", role: editor, full_name: "Bob")
    sign_in_as admin
    visit admin_users_path
  end

  it "filters the table in its Turbo Frame and keeps the URL in sync" do
    fill_in "Search", with: "alice"
    within("turbo-frame#users") do
      expect(page).to have_text("alice@test.local")
      expect(page).to have_no_text("bob@test.local")
    end
    expect(page).to have_current_path(/q=alice/)
    click_link "Email"
    expect(page).to have_current_path(/sort=email/)
  end

  it "creates a user in a modal that closes after saving" do
    click_link "New user"
    within("dialog") do
      fill_in "Email", with: "carol@test.local"
      fill_in "Full name", with: "Carol"
      select "Editor", from: "Role"
      click_button "Save"
    end
    expect(page).to have_no_css("dialog")
    expect(page).to have_text("User created and invited by email.")
    expect(page).to have_text("carol@test.local")
  end

  it "keeps the modal open with errors" do
    click_link "New user"
    within("dialog") do
      fill_in "Email", with: "alice@test.local"
      fill_in "Full name", with: "Dup"
      select "Editor", from: "Role"
      click_button "Save"
      expect(page).to have_text("Email already in use")
    end
  end

  it "selects rows and applies a bulk action" do
    expect(page).to have_no_button("Apply")
    check "Select Alice"
    check "Select Bob"
    expect(page).to have_text("2 selected")
    select "Deactivate", from: "Bulk action"
    accept_confirm { click_button "Apply" }
    expect(page).to have_text("2 users updated.")
    expect(User.where(email: %w[alice@test.local bob@test.local]).pluck(:is_active)).to all(be(false))
  end
end
