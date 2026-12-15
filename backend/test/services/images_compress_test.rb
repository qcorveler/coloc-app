require "test_helper"

class ImagesCompressTest < ActiveSupport::TestCase
  test "keeps a small image unchanged" do
    upload = png_file

    assert_same upload, Images::Compress.call(upload, max_edge: Images::Compress::PHOTO_MAX_EDGE)
  end

  test "ignores a file that is not an image" do
    assert_nil Images::Compress.call(text_file, max_edge: Images::Compress::PHOTO_MAX_EDGE)
  end

  test "shrinks an image over the storage target" do
    upload = ImageFixtures.heavy_png
    assert_operator upload.size, :>, 5.megabytes

    result = Images::Compress.call(upload, max_edge: Images::Compress::PHOTO_MAX_EDGE)

    assert_kind_of Hash, result
    assert_equal "image/jpeg", result.fetch(:content_type)
    assert_equal "affiche.jpg", result.fetch(:filename)
    assert_operator result.fetch(:io).size, :<=, Images::Compress::TARGET_BYTES
    assert_operator result.fetch(:io).size, :<, upload.size
  end

  private
    def png_file
      path = Rails.root.join("tmp/pixel.png")
      File.binwrite(path, Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="))
      Rack::Test::UploadedFile.new(path, "image/png", true)
    end

    def text_file
      path = Rails.root.join("tmp/note.txt")
      File.write(path, "bonjour")
      Rack::Test::UploadedFile.new(path, "text/plain", false, original_filename: "note.txt")
    end
end
