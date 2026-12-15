module Images
  class Compress
    TARGET_BYTES = 1.5.megabytes
    MAX_SOURCE_BYTES = 40.megabytes
    PHOTO_MAX_EDGE = 1600
    AVATAR_MAX_EDGE = 800
    TYPES = %w[image/jpeg image/png image/webp].freeze
    UNTYPED = %w[application/octet-stream binary/octet-stream].freeze
    QUALITIES = [ 82, 70, 58, 46, 34 ].freeze
    ALIASES = {
      "image/jpg" => "image/jpeg",
      "image/pjpeg" => "image/jpeg",
      "image/x-png" => "image/png"
    }.freeze

    def self.call(upload, max_edge:)
      new(upload, max_edge:).call
    end

    def self.vips_available?
      return @vips_available if defined?(@vips_available)

      require "vips"
      @vips_available = true
    rescue LoadError
      @vips_available = false
    end

    def self.sips_available?
      return @sips_available if defined?(@sips_available)

      @sips_available = system("sips", "-h", out: File::NULL, err: File::NULL) ? true : false
    end

    def self.warn_unavailable
      return if defined?(@warned)

      @warned = true
      Rails.logger.warn("[images] aucune librairie de compression disponible")
    end

    def initialize(upload, max_edge:)
      @upload = upload
      @max_edge = max_edge
    end

    def call
      return nil unless upload_file?
      return nil unless supported_type?
      return upload if upload.size <= TARGET_BYTES
      return upload if upload.size > MAX_SOURCE_BYTES

      shrink || upload
    end

    private

    attr_reader :upload, :max_edge

    def upload_file?
      upload.respond_to?(:tempfile) && upload.respond_to?(:content_type) &&
        upload.respond_to?(:size) && upload.respond_to?(:original_filename)
    end

    def supported_type?
      return true if TYPES.include?(normalized_type)
      return false if raw_type.present? && UNTYPED.exclude?(raw_type)

      TYPES.include?(detected_type)
    end

    def raw_type
      upload.content_type.to_s.split(";").first.to_s.strip.downcase
    end

    def normalized_type
      ALIASES.fetch(raw_type, raw_type)
    end

    def detected_type
      Marcel::MimeType.for(Pathname.new(source_path), name: upload.original_filename.to_s)
    rescue StandardError
      nil
    end

    def source_path
      upload.tempfile.path
    end

    def shrink
      if self.class.vips_available?
        shrink_with { |edge, quality| encode_with_vips(edge, quality) }
      elsif self.class.sips_available?
        shrink_with { |edge, quality| encode_with_sips(edge, quality) }
      else
        self.class.warn_unavailable
        nil
      end
    end

    def shrink_with
      best = nil
      edges.each do |edge|
        QUALITIES.each do |quality|
          best = prefer(best, yield(edge, quality))
          return packaged(best) if best && best.size <= TARGET_BYTES
        end
      end
      best ? packaged(best) : nil
    end

    def edges
      [ max_edge, (max_edge * 3) / 4, max_edge / 2 ].uniq
    end

    def encode_with_vips(edge, quality)
      image = Vips::Image.thumbnail(source_path, edge, height: edge, size: :down)
      image = image.flatten(background: [ 255, 255, 255 ]) if image.has_alpha?
      image = image.colourspace(:srgb)
      write_tempfile { |path| image.jpegsave(path, Q: quality, strip: true) }
    rescue Vips::Error => error
      Rails.logger.warn("[images] #{error.class}")
      nil
    end

    def encode_with_sips(edge, quality)
      write_tempfile do |path|
        system(
          "sips",
          "-s", "format", "jpeg",
          "-s", "formatOptions", quality.to_s,
          "-Z", edge.to_s,
          source_path,
          "--out", path,
          out: File::NULL,
          err: File::NULL
        )
      end
    rescue StandardError => error
      Rails.logger.warn("[images] #{error.class}")
      nil
    end

    def write_tempfile
      tempfile = Tempfile.new([ "coloc", ".jpg" ], binmode: true)
      path = tempfile.path
      tempfile.close
      written = yield(path)
      if written == false || !File.size?(path)
        discard(tempfile)
        return nil
      end

      tempfile.open
      tempfile.rewind
      tempfile
    rescue StandardError
      discard(tempfile)
      raise
    end

    def prefer(best, file)
      return best unless file

      if best.nil? || file.size < best.size
        discard(best)
        return file
      end

      discard(file)
      best
    end

    def packaged(file)
      file.rewind
      {
        io: file,
        filename: jpeg_filename,
        content_type: "image/jpeg"
      }
    end

    def jpeg_filename
      base = File.basename(upload.original_filename.to_s, ".*").strip
      base = "photo" if base.empty?
      "#{base}.jpg"
    end

    def discard(file)
      file&.close!
    rescue StandardError
      nil
    end
  end
end
