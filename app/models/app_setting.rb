# The single app settings row. `value` is the settings document as
# camelCase JSON (same shape as the API); logo and banner are Active Storage
# attachments on the row. `AppSetting.current` reads the document over the
# defaults, once per request or job.
class AppSetting < ApplicationRecord
  ROW_ID = "019a0000-0000-7000-8000-0000000000a1"
  IMAGE_MAX_BYTES = 5.megabytes

  has_one_attached :logo
  has_one_attached :banner
  validates :logo, :banner, image: { max_bytes: IMAGE_MAX_BYTES }

  class Document
    include ActiveModel::Model
    include ActiveModel::Attributes

    TEXT = %i[tagline description support_email support_phone login_notice email_footer
              address district city province country postal_code].freeze
    PUBLIC = %i[app_name tagline support_email login_notice].freeze

    attribute :app_name, :string, default: "Rekanara"
    TEXT.each { attribute it, :string }
    attribute :timezone, :string, default: "Asia/Jakarta"
    attribute :currency, :string, default: "IDR"
    attribute :latitude, :float
    attribute :longitude, :float
    attribute :maintenance_retention_days, :integer, default: 90
    attribute :push_notifications_enabled, :boolean, default: true

    validates :app_name, length: { in: 1..100 }
    validates :timezone, inclusion: { in: ActiveSupport::TimeZone::MAPPING.values.uniq + %w[UTC] }
    validates :currency, length: { is: 3 }
    validates :tagline, length: { maximum: 150 }
    validates :description, :email_footer, length: { maximum: 1000 }
    validates :support_phone, length: { maximum: 30 }
    validates :login_notice, length: { maximum: 500 }
    validates :address, length: { maximum: 200 }
    validates :district, :city, :province, :country, length: { maximum: 100 }
    validates :postal_code, length: { maximum: 20 }
    validates :support_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_nil: true
    validates :latitude, numericality: { in: -90..90 }, allow_nil: true
    validates :longitude, numericality: { in: -180..180 }, allow_nil: true
    validates :maintenance_retention_days, numericality: { only_integer: true, in: 7..3650 }

    def self.model_name = ActiveModel::Name.new(self, nil, "Settings")

    # Builds from camelCase or snake_case keys; unknown keys are ignored.
    def self.from_json(hash)
      new(hash.to_h.transform_keys { it.to_s.underscore }.slice(*attribute_names))
    end

    # Trims strings and turns empty optionals into nil.
    def normalize!
      self.app_name = app_name.to_s.strip
      self.timezone = timezone.to_s.strip
      self.currency = currency.to_s.strip.upcase
      TEXT.each { public_send("#{it}=", public_send(it)&.strip.presence) }
      self
    end

    def full_address = [ address, district, city, province, country, postal_code ].compact.join(", ")
    def as_json(*) = attributes.transform_keys { it.camelize(:lower) }
    def public_json = as_json.slice(*PUBLIC.map { it.to_s.camelize(:lower) })
  end

  class << self
    def instance = create_or_find_by!(id: ROW_ID)
    def current = Current.settings ||= Document.from_json(find_by(id: ROW_ID)&.value || {})

    # Replaces the document (and the images when given) in one save, audited.
    # `images` takes logo:/banner: (an upload or blob) and remove_logo:/remove_banner:.
    def replace!(document, **images)
      document.normalize!.validate!
      setting = instance
      before = setting.value
      setting.value = document.as_json
      %i[logo banner].each do |name|
        setting.public_send(name).detach if images[:"remove_#{name}"]
        setting.public_send("#{name}=", images[name]) if images[name].present?
      end
      setting.save!
      Current.settings = nil
      AuditLog.record("settings.update", "settings", ROW_ID, before:, after: setting.value)
      document
    end
  end
end
