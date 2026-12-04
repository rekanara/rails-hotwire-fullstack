class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class
  # The N+1 guard (tests only): app models raise on a lazy load inside a
  # collection. Framework models (Active Storage, Action Text) are left alone.
  self.strict_loading_by_default = Rails.env.test?
  # Only N+1 patterns raise; a single record may still load lazily.
  self.strict_loading_mode = :n_plus_one_only

  # Time-ordered UUIDv7 keys (the column default is a v4 fallback).
  before_create { self.id ||= SecureRandom.uuid_v7 if self.class.columns_hash["id"]&.sql_type == "uuid" }
end
