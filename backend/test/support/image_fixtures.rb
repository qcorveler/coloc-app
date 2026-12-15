require "zlib"

module ImageFixtures
  module_function

  def heavy_png
    path = Rails.root.join("tmp/heavy-photo.png")
    File.open(path, File::RDWR | File::CREAT, 0o644) do |file|
      file.flock(File::LOCK_EX)
      if file.size <= 5.megabytes
        file.rewind
        file.truncate(0)
        file.write(png_bytes)
        file.flush
      end
    end
    Rack::Test::UploadedFile.new(path, "image/png", true, original_filename: "affiche.png")
  end

  def png_bytes
    width = 1700
    height = 1700
    raw = String.new(capacity: height * (1 + width * 3))
    rng = Random.new(42)
    height.times do
      raw << "\x00"
      raw << rng.bytes(width * 3)
    end
    ihdr = [ width, height, 8, 2, 0, 0, 0 ].pack("NNCCCCC")
    idat = Zlib::Deflate.deflate(raw, Zlib::NO_COMPRESSION)
    png_signature + chunk("IHDR", ihdr) + chunk("IDAT", idat) + chunk("IEND", "")
  end

  def png_signature
    "\x89PNG\r\n\x1A\n".b
  end

  def chunk(type, data)
    [ data.bytesize ].pack("N") + type + data + [ Zlib.crc32(type + data) ].pack("N")
  end
end
