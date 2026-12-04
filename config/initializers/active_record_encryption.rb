# Active Record Encryption (the TOTP secret) keyed from secret_key_base, so
# production needs one secret only. Keys under `active_record_encryption:` in
# the credentials win when present (Rails reads them itself); set them before
# you ever rotate secret_key_base, or encrypted columns become unreadable.
Rails.application.config.after_initialize do
  next if Rails.application.credentials.active_record_encryption.present?
  derive = ->(name) { Rails.application.key_generator.generate_key("active_record_encryption/#{name}", 32).unpack1("H*") }
  ActiveRecord::Encryption.configure(
    primary_key: derive.("primary"), deterministic_key: derive.("deterministic"), key_derivation_salt: derive.("salt")
  )
end
