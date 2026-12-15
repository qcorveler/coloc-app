module CompressesImage
  extend ActiveSupport::Concern

  class_methods do
    def compresses_image(name, max_edge:)
      before_validation do
        compress_image_attachment(name.to_s, max_edge)
      end
    end
  end

  private
  def compress_image_attachment(name, max_edge)
    change = attachment_changes[name]
    return unless change.respond_to?(:attachable)

    upload = change.attachable
    compressed = Images::Compress.call(upload, max_edge:)
    return if compressed.nil? || compressed.equal?(upload)

    public_send(name).attach(compressed)
  end
end
