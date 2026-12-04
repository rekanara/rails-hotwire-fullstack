require "rails_helper"

RSpec.describe "Notifications and devices" do
  let!(:user) { create_user("me@test.local") }
  let!(:other) { create_user("other@test.local") }

  before do
    Notifier.notify([ user.id, other.id ], kind: "info", title: "Hello", body: "There", dedupe_key: "hello")
    Notifier.notify([ user.id ], kind: "info", title: "Second", body: "Again", dedupe_key: "second")
    sign_in user
  end

  it "lists, filters and marks read" do
    get notifications_path(filter: "unread")
    expect(response.body).to include("Hello").and include("Second")
    mine = user.notifications.find_by!(dedupe_key: "hello")
    post read_notification_path(mine)
    expect(mine.reload).to be_read
    post read_all_notifications_path
    expect(user.notifications.unread).to be_empty
    expect(other.notifications.unread.count).to eq(1)
  end

  it "never touches another user's notification" do
    post read_notification_path(other.notifications.sole)
    expect(response).to have_http_status(:not_found)
  end

  it "removes only your own push devices" do
    mine = user.devices.create!(device_id: "d1", token: "t1")
    theirs = other.devices.create!(device_id: "d2", token: "t2")
    get account_sessions_path
    expect(response.body).to include("d1").or include(mine.label)
    delete account_device_path(theirs)
    expect(response).to have_http_status(:not_found)
    delete account_device_path(mine)
    expect(Device.where(id: [ mine.id, theirs.id ]).pluck(:id)).to eq([ theirs.id ])
  end
end
