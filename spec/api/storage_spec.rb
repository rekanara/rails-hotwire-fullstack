require "rails_helper"

# Files go to Active Storage (Disk in tests, MinIO/S3 elsewhere).
RSpec.describe "File storage" do
  let(:admin) { admin_token }
  let(:png) { Rails.root.join("spec/fixtures/files/pixel.png").binread }

  it "stores avatars and replaces the old one" do
    api_upload "/account/avatar", "file", "avatar.png", png, token: admin
    expect_status 201
    first = data["avatarUrl"]
    expect(first).to start_with("http://web.test/rails/active_storage/blobs/redirect/")
    api_upload "/account/avatar", "file", "again.png", png, token: admin
    expect(data["avatarUrl"]).not_to eq(first)
    api :get, "/auth/me", token: admin
    expect(data["avatarUrl"]).to eq(Api::Json.blob_url(User.find_by(email: "admin@test.local").avatar))

    api_upload "/account/avatar", "file", "x.svg", "<svg/>", token: admin
    expect_status 400, "INVALID_AVATAR"
  end

  it "keeps attachments private behind signed, expiring URLs" do
    api_upload "/attachments", "file", "note é.txt", "private", token: admin, type: "text/plain"
    expect_status 201
    expect(data).to include("filename" => "note é.txt", "size" => 7)
    expect(data["url"]).to include("/rails/active_storage/disk/")
    id = data["id"]
    api :get, "/attachments", token: admin
    expect(data.map { it["id"] }).to eq([ id ])

    other = seed_user("other@test.local").then { login("other@test.local").first }
    api :get, "/attachments", token: other
    expect(data).to eq([])
    api :delete, "/attachments/#{id}", token: other
    expect_status 404, "ATTACHMENT_NOT_FOUND"
    api :delete, "/attachments/#{id}", token: admin
    expect_status 204

    api_upload "/attachments", "file", "empty.txt", "", token: admin
    expect_status 400, "INVALID_ATTACHMENT"
  end

  it "uploads branding and announcement images by magic bytes, attachable by URL" do
    api_upload "/settings/image", "image", "logo.png", png, token: admin
    expect_status 201
    logo = data["url"]
    api_upload "/settings/image", "image", "logo.png", "GIF89a not really", token: admin
    expect_status 400, "INVALID_IMAGE"

    api :put, "/settings", { appName: "Acme", logoUrl: logo }, token: admin
    expect_status 200
    expect(AppSetting.instance.logo).to be_attached
    api :get, "/settings/public"
    expect(data["logoUrl"]).to be_present
    api :put, "/settings", { appName: "Acme", logoUrl: nil }, token: admin
    expect(AppSetting.instance.logo).not_to be_attached

    api_upload "/announcements/image", "image", "cover.png", png, token: admin
    expect_status 201
    api :post, "/announcements", { title: "Cover", content: "x", imageUrl: data["url"], status: "draft" }, token: admin
    expect(Announcement.find(data["id"]).image).to be_attached
  end
end
