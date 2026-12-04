module Api
  # The JSON shapes of the API contract (camelCase). Kept here rather than
  # as `as_json` on the models, so the web never depends on them and the
  # API folder can be deleted whole.
  module Json
    module_function

    def url_helpers = Rails.application.routes.url_helpers

    # A permanent app URL for an attachment or blob (redirects to storage).
    def blob_url(attachment) = attachment.is_a?(ActiveStorage::Blob) || attachment&.attached? ? url_helpers.rails_blob_url(attachment) : nil

    # The blob behind an uploaded-image URL this app handed out, else nil.
    def blob_from_url(url)
      signed_id = url.to_s[%r{/rails/active_storage/blobs/(?:redirect/|proxy/)?([^/]+)/}, 1]
      signed_id && ActiveStorage::Blob.find_signed(signed_id)
    end

    def user(user)
      {
        id: user.id, email: user.email, fullName: user.full_name, avatarUrl: blob_url(user.avatar), roleId: user.role_id,
        roleName: user.role&.name, isActive: user.is_active, invited: user.invited?, emailVerifiedAt: user.email_verified_at,
        deletedAt: user.deleted_at, lastLoginAt: user.last_login_at, createdAt: user.created_at
      }
    end

    def announcement(a)
      {
        id: a.id, title: a.title, content: a.content&.body&.to_html.to_s, imageUrl: a.image.attached? ? blob_url(a.image) : a.image_url,
        isPinned: a.is_pinned, status: a.status, publishedAt: a.published_at, notifiedAt: a.notified_at,
        authorName: a.author.full_name || a.author.email, createdAt: a.created_at, updatedAt: a.updated_at
      }
    end

    def notification(n) = { id: n.id, type: n.kind, title: n.title, body: n.body, data: n.data, readAt: n.read_at, createdAt: n.created_at }

    def audit_log(l)
      { id: l.id, actorUserId: l.actor_id, action: l.action, entityType: l.entity_type, entityId: l.entity_id,
        before: l.before, after: l.after, createdAt: l.created_at }
    end

    def api_key(k)
      { id: k.id, name: k.name, prefix: k.prefix, isActive: k.is_active, lastUsedAt: k.last_used_at, createdAt: k.created_at }
        .tap { it[:key] = k.secret if k.secret }
    end

    def session(s, current_id:)
      { id: s.id, userAgent: s.user_agent, ipAddress: s.ip_address, createdAt: s.created_at, lastUsedAt: s.last_used_at, current: s.id == current_id }
    end

    # Private files are handed out as short-lived signed storage URLs.
    def attachment(att)
      { id: att.id, filename: att.filename.to_s, contentType: att.content_type, size: att.byte_size,
        url: att.blob.url(expires_in: 1.hour, disposition: :attachment, filename: att.filename), createdAt: att.created_at }
    end

    def settings(document)
      record = AppSetting.find_by(id: AppSetting::ROW_ID)
      document.as_json.merge("logoUrl" => blob_url(record&.logo), "bannerUrl" => blob_url(record&.banner))
    end
  end
end
