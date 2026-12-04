require "rails_helper"

RSpec.describe "API keys", type: :system do
  before { sign_in_as create_admin }

  it "creates a key in a modal and shows the secret once" do
    visit admin_api_keys_path
    click_link "New API key"
    within("dialog") do
      fill_in "Name", with: "Billing"
      click_button "Save"
      expect(page).to have_text("It will not be shown again.")
      expect(find_field("API key").value).to start_with("rk_")
      click_link "Done"
    end
    expect(page).to have_no_css("dialog")
    expect(page).to have_css("td", text: "Billing")
    expect(page).to have_no_text("It will not be shown again.")
  end
end
