require "rails_helper"

RSpec.describe "Announcements" do
  let!(:admin) { create_admin }
  let!(:reader) { create_user("reader@test.local", [ perm("announcements.view") ]) }

  def publish(title, **attrs)
    Announcement.create!(title:, content: "<p>Body of #{title}</p>", status: "published", author: admin, **attrs)
  end

  describe "admin" do
    before { sign_in admin }

    it "drafts, publishes once (notifying everyone), pins and deletes" do
      get new_admin_announcement_path
      post admin_announcements_path, params: { announcement: { title: "Hello", content: "<p>World</p>", status: "draft", image: upload } }
      a = Announcement.find_by!(title: "Hello")
      expect(a.image).to be_attached
      expect(Notification.count).to eq(0)

      get edit_admin_announcement_path(a)
      patch admin_announcement_path(a), params: { announcement: { status: "published", is_pinned: "1" } }
      expect(a.reload).to have_attributes(status: "published", is_pinned: true, notified_at: be_present)
      expect(Notification.where(kind: "announcement").pluck(:user_id)).to contain_exactly(admin.id, reader.id)

      patch admin_announcement_path(a), params: { announcement: { title: "Hello again", remove_image: "1" } }
      expect(a.reload.image).not_to be_attached
      expect(Notification.count).to eq(2) # never twice

      get admin_announcements_path(status: "published", q: "again")
      expect(response.body).to include("Hello again")
      delete admin_announcement_path(a)
      expect(Announcement.exists?(a.id)).to be(false)
      expect(AuditLog.where(entity_id: a.id).pluck(:action)).to contain_exactly("announcement.create", "announcement.update", "announcement.update", "announcement.delete")
    end

    it "re-renders with errors" do
      post admin_announcements_path, params: { announcement: { title: "", content: "", status: "draft" } }
      expect(response).to have_http_status(:unprocessable_content)
      post admin_announcements_path, params: { announcement: { title: "Img", content: "x", status: "draft", image_url: "javascript:alert(1)" } }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "feed" do
    before { sign_in reader }

    it "lists published ones, pinned first, and hides drafts" do
      publish("Older", published_at: 2.days.ago)
      publish("Pinned one", is_pinned: true)
      draft = Announcement.create!(title: "Secret draft", content: "x", status: "draft", author: admin)
      Notification.delete_all # the bell would list the titles too
      get announcements_path
      expect(response.body.index("Pinned one")).to be < response.body.index("Older")
      expect(response.body).not_to include("Secret draft")
      get announcements_path(q: "older")
      expect(response.body).not_to include("Pinned one")
      get announcement_path(draft)
      expect(response).to have_http_status(:not_found)
      get admin_announcements_path
      expect(response).to have_http_status(:forbidden)
    end

    it "shows one with its rich text" do
      a = publish("Full")
      get announcement_path(a)
      expect(response.body).to include("Body of Full")
    end
  end
end
