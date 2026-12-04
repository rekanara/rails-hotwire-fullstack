# Validates an Active Storage attachment as a raster image:
#
#   validates :avatar, image: { max_bytes: 2.megabytes }
#
# The content type is what Active Storage identified from the bytes (Marcel),
# not the browser's claim. SVG is refused (it can carry scripts).
class ImageValidator < ActiveModel::EachValidator
  TYPES = %w[image/jpeg image/png image/webp].freeze

  def validate_each(record, attribute, attachment)
    return unless attachment.attached?
    blob = attachment.blob
    record.errors.add(attribute, :image_type) unless TYPES.include?(blob.content_type)
    max = options.fetch(:max_bytes, 5.megabytes)
    record.errors.add(attribute, :image_size, max: max / 1.megabyte) if blob.byte_size > max
  end
end
