# reencode uploaded icons
module IconAttachable
  extend ActiveSupport::Concern

  ICON_MAX_DIMENSION = 4000
  ICON_MAX_FRAMES = 60
  ICON_OUTPUT_PX = 100
  ALLOWED_LOADERS = %w[png jpeg jpg gif].freeze

  included do
    has_one_attached :icon do |attachable|
      attachable.variant(:standard, resize_to_limit: [ICON_OUTPUT_PX, ICON_OUTPUT_PX], loader: { n: 1 })
    end

    before_save :sanitize_icon_upload, if: -> { attachment_changes["icon"].is_a?(ActiveStorage::Attached::Changes::CreateOne) }
  end

  def self.attachable_bytes(attachable)
    case attachable
    when ActionDispatch::Http::UploadedFile, Rack::Test::UploadedFile
      attachable.tempfile.rewind
      attachable.tempfile.read
    when Hash
      io = attachable[:io]
      io.rewind if io.respond_to?(:rewind)
      io.read
    when ActiveStorage::Blob then attachable.download
    when String then ActiveStorage::Blob.find_signed(attachable)&.download # signed_id
    else
      attachable.respond_to?(:download) ? attachable.download : nil
    end
  end

  def self.verify_and_reencode(raw)
    image = Vips::Image.new_from_buffer(raw, "", access: :sequential)

    loader = image.get("vips-loader").to_s.sub(/load.*\z/, "").downcase
    return unless ALLOWED_LOADERS.include?(loader)
    return if image.width < 1 || image.height < 1 || image.width > ICON_MAX_DIMENSION || image.height > ICON_MAX_DIMENSION

    frames = image.get_typeof("n-pages").zero? ? 1 : image.get("n-pages")
    return if frames > ICON_MAX_FRAMES

    thumb = Vips::Image.thumbnail_buffer(raw, ICON_OUTPUT_PX, height: ICON_OUTPUT_PX, size: :down)
    { data: thumb.write_to_buffer(".png[strip]"), ext: "png", content_type: "image/png" }
  rescue
    nil
  end

  private

  def sanitize_icon_upload
    raw = IconAttachable.attachable_bytes(attachment_changes["icon"].attachable)
    return reject_icon if raw.blank?
    clean = IconAttachable.verify_and_reencode(raw)
    return reject_icon unless clean
    self.icon = { io: StringIO.new(clean[:data]), filename: "icon.#{clean[:ext]}", content_type: clean[:content_type] }
  rescue => e
    Rails.logger.warn "[icon] rejected upload: #{e.class}: #{e.message}"
    reject_icon
  end

  def reject_icon
    errors.add(:icon, :invalid_format)
    icon.detach if icon.attached?
    throw :abort
  end
end
