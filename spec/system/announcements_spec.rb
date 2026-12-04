require "rails_helper"

RSpec.describe "Announcements", type: :system do
  let!(:admin) { create_admin("admin@test.local", full_name: "Admin") }
  let!(:reader) { create_user("reader@test.local", [ perm("announcements.view") ], full_name: "Reader") }

  it "publishes a rich-text announcement and the reader's bell lights up live" do
    using_session(:reader) do
      sign_in_as reader
      visit announcements_path
      expect(page).to have_text("No announcements yet.")
      expect(page).to have_no_css("#notification_badge span")
    end

    sign_in_as admin
    visit new_admin_announcement_path
    fill_in "Title", with: "Office closed Friday"
    fill_in_rich_textarea "Content", with: "Enjoy the long weekend."
    select "Published", from: "Status"
    check "Pin to the top"
    click_button "Save"
    expect(page).to have_text("Announcement saved.")

    using_session(:reader) do
      # Turbo Stream over Action Cable: no reload.
      expect(page).to have_css("#notification_badge", text: "1")
      click_button "Notifications"
      expect(page).to have_text("Office closed Friday")
      visit announcements_path
      click_link "Office closed Friday"
      expect(page).to have_text("Enjoy the long weekend.")
      expect(page).to have_text("Pinned")
    end
  end
end
