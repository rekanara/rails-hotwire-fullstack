# Content Security Policy: scripts only from this origin plus the per-request
# nonce (importmap's inline module map, Turbo's progress bar). Active Storage
# images and direct uploads may use the S3/MinIO endpoint.
Rails.application.configure do
  storage = Rails.configuration.app.s3_endpoint
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.base_uri    :self
    policy.font_src    :self, :data
    policy.img_src     :self, :data, :blob, *[ storage, ("https:" if Rails.env.production?) ].compact
    policy.object_src  :none
    policy.script_src  :self
    policy.style_src   :self, :unsafe_inline # Trix and Turbo set inline styles
    # Direct uploads (Trix attachments) PUT straight to the storage endpoint.
    policy.connect_src :self, *[ storage, ("https:" if Rails.env.production?) ].compact, *([ "ws://localhost:*" ] if Rails.env.development?)
    policy.frame_ancestors :none
    policy.form_action :self
  end
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
