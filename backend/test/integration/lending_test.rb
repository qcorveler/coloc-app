require "test_helper"

class LendingTest < ActionDispatch::IntegrationTest
  setup do
    https!
    @owner = create_user("owner@coloc.test", first_name: "Sam")
    sign_in(@owner)
    @coloc = create_coloc
    LendingFolder.ensure_catalog!
    @cuisine = LendingFolder.find_by!(name: "Cuisine", coloc_id: nil)
  end

  test "requires a member" do
    delete api_session_path, as: :json
    get api_coloc_lending_path(@coloc), as: :json
    assert_response :unauthorized

    outsider = create_user("out@coloc.test")
    sign_in(outsider)
    get api_coloc_lending_path(@coloc), as: :json
    assert_response :forbidden
  end

  test "lists the shared bank" do
    get api_coloc_lending_path(@coloc), as: :json

    assert_response :success
    names = JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }
    assert_includes names, "Cuisine"
    assert_includes names, "Autre"
    assert_empty JSON.parse(response.body).fetch("items")
  end

  test "stores a photo larger than 5 Mo after compression" do
    upload = ImageFixtures.heavy_png
    assert_operator upload.size, :>, 5.megabytes

    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: upload, name: "Affiche"),
      headers: requested_with

    assert_response :created
    item = LendingItem.find(JSON.parse(response.body).dig("item", "id"))
    assert item.photo.attached?
    assert_equal "image/jpeg", item.photo.blob.content_type
    assert_operator item.photo.blob.byte_size, :<=, Images::Compress::TARGET_BYTES
    assert_operator item.photo.blob.byte_size, :<, upload.size
  end

  test "adds an item with a photo and refuses a file that is not an image" do
    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: png_file),
      headers: requested_with
    assert_response :created
    body = JSON.parse(response.body).fetch("item")
    assert_equal "Perceuse", body.fetch("name")
    assert_equal "Filaire", body.fetch("description")
    assert_equal @cuisine.id, body.fetch("folder_id")
    assert_includes body.fetch("photo_url"), "/rails/active_storage/representations/"
    assert_equal @owner.id, body.dig("owner", "id")

    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: text_file, name: "Notice"),
      headers: requested_with
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "photo"

    post api_coloc_lending_items_path(@coloc),
      params: { name: "Livre", description: "Roman", folder_id: @cuisine.id },
      as: :json
    assert_response :created
    assert_nil JSON.parse(response.body).dig("item", "photo_url")
  end

  test "adds an item for another member and refuses someone outside the coloc" do
    lea = create_user("lea-owner@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)

    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: png_file, name: "Lampe", owner_id: lea.id),
      headers: requested_with
    assert_response :created
    assert_equal lea.id, JSON.parse(response.body).dig("item", "owner", "id")

    get api_coloc_lending_path(@coloc), as: :json
    member_ids = JSON.parse(response.body).fetch("members").map { |member| member.fetch("id") }
    assert_includes member_ids, lea.id
    assert_includes member_ids, @owner.id

    outsider = create_user("stranger@coloc.test")
    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: png_file, name: "Vélo", owner_id: outsider.id),
      headers: requested_with
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "coloc"
  end

  test "refuses to rename a system folder" do
    patch api_coloc_lending_folder_path(@coloc, @cuisine), params: { name: "Bouffe" }, as: :json
    assert_response :unprocessable_entity
    assert_equal "Cuisine", @cuisine.reload.name
  end

  test "hides a system folder for this coloc and keeps it for the others" do
    menage = LendingFolder.find_by!(name: "Ménage", coloc_id: nil)
    delete api_coloc_lending_folder_path(@coloc, menage), as: :json
    assert_response :no_content
    assert LendingFolder.exists?(menage.id)
    get api_coloc_lending_path(@coloc), as: :json
    assert_not_includes JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }, "Ménage"

    post api_coloc_lending_folders_path(@coloc), params: { name: "Épices", parent_id: @cuisine.id }, as: :json
    assert_response :created
    spices_id = JSON.parse(response.body).dig("folder", "id")
    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: png_file, name: "Mixer"),
      headers: requested_with
    assert_response :created
    mixer_id = JSON.parse(response.body).dig("item", "id")

    delete api_coloc_lending_folder_path(@coloc, @cuisine), as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "pas vide"

    other = create_user("bank@coloc.test", first_name: "Noa")
    sign_in(other)
    second = create_coloc
    post api_coloc_lending_items_path(second),
      params: item_params(photo: png_file, name: "Fouet"),
      headers: requested_with
    assert_response :created
    whisk_id = JSON.parse(response.body).dig("item", "id")

    sign_in(@owner)
    delete api_coloc_lending_folder_path(@coloc, @cuisine, purge: true), as: :json
    assert_response :no_content
    assert LendingFolder.exists?(@cuisine.id)
    assert_not LendingFolder.exists?(spices_id)
    assert_not LendingItem.exists?(mixer_id)
    assert LendingItem.exists?(whisk_id)

    get api_coloc_lending_path(@coloc), as: :json
    names = JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }
    assert_not_includes names, "Cuisine"
    assert_not_includes names, "Épices"

    LendingFolder.ensure_catalog!
    get api_coloc_lending_path(@coloc), as: :json
    names = JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }
    assert_not_includes names, "Cuisine"

    sign_in(other)
    get api_coloc_lending_path(second), as: :json
    names = JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }
    assert_includes names, "Cuisine"
    assert_includes JSON.parse(response.body).fetch("items").map { |item| item.fetch("name") }, "Fouet"
  end

  test "creates a subfolder under a system or custom root and refuses a third level" do
    post api_coloc_lending_folders_path(@coloc), params: { name: "Perceuses", parent_id: @cuisine.id }, as: :json
    assert_response :created
    drills = JSON.parse(response.body).fetch("folder")
    assert_equal @cuisine.id, drills.fetch("parent_id")
    assert_equal false, drills.fetch("system")

    post api_coloc_lending_folders_path(@coloc), params: { name: "Vis", parent_id: drills.fetch("id") }, as: :json
    assert_response :unprocessable_entity

    post api_coloc_lending_folders_path(@coloc), params: { name: "Atelier" }, as: :json
    assert_response :created
    workshop = JSON.parse(response.body).fetch("folder")
    assert_nil workshop.fetch("parent_id")

    post api_coloc_lending_folders_path(@coloc), params: { name: "Outils", parent_id: workshop.fetch("id") }, as: :json
    assert_response :created
    assert_equal workshop.fetch("id"), JSON.parse(response.body).dig("folder", "parent_id")
  end

  test "rejects a sibling name and a custom root that copies the bank" do
    post api_coloc_lending_folders_path(@coloc), params: { name: "Perceuses", parent_id: @cuisine.id }, as: :json
    assert_response :created
    post api_coloc_lending_folders_path(@coloc), params: { name: " perceuses ", parent_id: @cuisine.id }, as: :json
    assert_response :unprocessable_entity

    post api_coloc_lending_folders_path(@coloc), params: { name: "Cuisine" }, as: :json
    assert_response :unprocessable_entity
  end

  test "refuses to delete a folder that still has an item or a subfolder" do
    post api_coloc_lending_folders_path(@coloc), params: { name: "Atelier" }, as: :json
    workshop_id = JSON.parse(response.body).dig("folder", "id")
    post api_coloc_lending_folders_path(@coloc), params: { name: "Outils", parent_id: workshop_id }, as: :json
    assert_response :created

    delete api_coloc_lending_folder_path(@coloc, workshop_id), as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "pas vide"

    post api_coloc_lending_folders_path(@coloc), params: { name: "Boîte" }, as: :json
    box_id = JSON.parse(response.body).dig("folder", "id")
    post api_coloc_lending_items_path(@coloc),
      params: item_params(photo: png_file, folder_id: box_id),
      headers: requested_with
    assert_response :created
    item_id = JSON.parse(response.body).dig("item", "id")
    delete api_coloc_lending_folder_path(@coloc, box_id), as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "pas vide"

    delete api_coloc_lending_folder_path(@coloc, box_id, purge: true), as: :json
    assert_response :no_content
    assert_not LendingFolder.exists?(box_id)
    assert_not LendingItem.exists?(item_id)

    delete api_coloc_lending_folder_path(@coloc, workshop_id, purge: true), as: :json
    assert_response :no_content
    assert_not LendingFolder.exists?(workshop_id)
    assert_empty LendingFolder.where(parent_id: workshop_id)
  end

  test "hides a custom subfolder from another coloc" do
    post api_coloc_lending_folders_path(@coloc), params: { name: "Perceuses", parent_id: @cuisine.id }, as: :json
    assert_response :created

    other = create_user("other@coloc.test", first_name: "Noa")
    sign_in(other)
    second = create_coloc
    get api_coloc_lending_path(second), as: :json
    assert_response :success
    names = JSON.parse(response.body).fetch("folders").map { |folder| folder.fetch("name") }
    assert_includes names, "Cuisine"
    assert_not_includes names, "Perceuses"
  end

  test "keeps the lending page available after a request when avatars exist" do
    item_id = create_item
    @owner.avatar.attach(png_file)
    lea = create_user("lea@coloc.test", first_name: "Léa")
    lea.avatar.attach(png_file)
    @coloc.add_member(lea)
    sign_in(lea)

    post api_coloc_borrow_requests_path(@coloc),
      params: { lending_item_id: item_id, message: "Pour samedi" },
      as: :json

    assert_response :created
    created = JSON.parse(response.body).fetch("borrow_request")
    assert_match %r{\Ahttps?://}, created.dig("owner", "avatar_url")
    assert_match %r{\Ahttps?://}, created.dig("requester", "avatar_url")

    get api_coloc_lending_path(@coloc), as: :json
    assert_response :success
    outgoing = JSON.parse(response.body).fetch("outgoing_requests")
    assert_equal [ item_id ], outgoing.map { |entry| entry.fetch("item_id") }
    item = JSON.parse(response.body).fetch("items").find { |entry| entry.fetch("id") == item_id }
    assert_equal "pending", item.dig("my_request", "status")
    assert_match %r{\Ahttps?://}, item.dig("owner", "avatar_url")

    sign_in(@owner)
    get api_coloc_lending_path(@coloc), as: :json
    assert_response :success
    incoming = JSON.parse(response.body).fetch("incoming_requests")
    assert_equal "Léa", incoming.dig(0, "requester", "first_name")
    assert_match %r{\Ahttps?://}, incoming.dig(0, "requester", "avatar_url")
    owned = JSON.parse(response.body).fetch("items").find { |entry| entry.fetch("id") == item_id }
    assert_equal 1, owned.fetch("pending_requests").size
  end

  test "sends a borrow request and notifies the owner" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    subscribe(@owner, "https://push.example.test/sam")
    sign_in(lea)

    sent = capture_pushes do
      post api_coloc_borrow_requests_path(@coloc),
        params: { lending_item_id: item_id, message: " Pour le weekend " },
        as: :json
    end

    assert_response :created
    body = JSON.parse(response.body).fetch("borrow_request")
    assert_equal "pending", body.fetch("status")
    assert_equal "Pour le weekend", body.fetch("message")
    assert_equal [ "https://push.example.test/sam" ], sent.map { |payload| payload.fetch(:endpoint) }
    notification = JSON.parse(sent.first.fetch(:message))
    assert_equal "Léa voudrait emprunter Perceuse", notification.fetch("body")
    assert_equal "/colocs/#{@coloc.id}/prets", notification.fetch("path")
  end

  test "keeps the request when the push fails" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    subscribe(@owner, "https://push.example.test/sam")
    sign_in(lea)

    capture_push_error(WebPush::PushServiceError.new(push_response, "push.example.test")) do
      post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    end

    assert_response :created
    assert_equal 1, BorrowRequest.where(requester: lea, status: "pending").count
    assert_equal 1, @owner.push_subscriptions.count
  end

  test "blocks a request for your own item or an item already lent" do
    item_id = create_item
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "propre objet"

    lea = create_user("lea@coloc.test", first_name: "Léa")
    cam = create_user("cam@coloc.test", first_name: "Cam")
    @coloc.add_member(lea)
    @coloc.add_member(cam)
    sign_in(lea)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :created
    request_id = JSON.parse(response.body).dig("borrow_request", "id")

    sign_in(@owner)
    patch api_coloc_borrow_request_path(@coloc, request_id), params: { status: "accepted" }, as: :json
    assert_response :success

    sign_in(cam)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "déjà prêté"
  end

  test "accepting a request declines the other pending ones" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    cam = create_user("cam@coloc.test", first_name: "Cam")
    @coloc.add_member(lea)
    @coloc.add_member(cam)
    subscribe(lea, "https://push.example.test/lea")

    sign_in(lea)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :created
    lea_request = JSON.parse(response.body).dig("borrow_request", "id")

    sign_in(cam)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :created
    cam_request = JSON.parse(response.body).dig("borrow_request", "id")

    sign_in(@owner)
    sent = capture_pushes do
      patch api_coloc_borrow_request_path(@coloc, lea_request), params: { status: "accepted" }, as: :json
    end

    assert_response :success
    assert_equal "accepted", BorrowRequest.find(lea_request).status
    assert_equal "declined", BorrowRequest.find(cam_request).status
    assert_equal [ "Sam accepte de te prêter Perceuse" ], sent.map { |payload| JSON.parse(payload.fetch(:message)).fetch("body") }
  end

  test "lets the borrower mark the item returned and ask again" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    sign_in(lea)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    request_id = JSON.parse(response.body).dig("borrow_request", "id")
    sign_in(@owner)
    patch api_coloc_borrow_request_path(@coloc, request_id), params: { status: "accepted" }, as: :json
    assert_response :success

    sign_in(lea)
    patch api_coloc_borrow_request_path(@coloc, request_id), params: { status: "returned" }, as: :json
    assert_response :success
    assert_equal "returned", BorrowRequest.find(request_id).status

    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :created
  end

  test "adds a common item that any member can edit" do
    post api_coloc_lending_items_path(@coloc),
      params: { name: "Aspirateur", description: "Partagé", folder_id: @cuisine.id, owner_id: "common" },
      as: :json

    assert_response :created
    created = JSON.parse(response.body).fetch("item")
    assert_nil created.dig("owner", "id")
    assert_equal "La coloc", created.dig("owner", "first_name")
    item_id = created.fetch("id")

    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    sign_in(lea)
    patch api_coloc_lending_item_path(@coloc, item_id),
      params: { name: "Balai", description: "Partagé", folder_id: @cuisine.id, owner_id: "common" },
      as: :json

    assert_response :success
    assert_equal "Balai", LendingItem.find(item_id).name
    assert_nil LendingItem.find(item_id).owner_id

    delete api_coloc_lending_item_path(@coloc, item_id), as: :json
    assert_response :no_content
    assert_not LendingItem.exists?(item_id)
  end

  test "borrows a common item immediately without notifying anyone" do
    post api_coloc_lending_items_path(@coloc),
      params: { name: "Aspirateur", description: "Partagé", folder_id: @cuisine.id, owner_id: "common" },
      as: :json
    assert_response :created
    item_id = JSON.parse(response.body).dig("item", "id")
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    subscribe(@owner, "https://push.example.test/sam")
    sign_in(lea)

    sent = capture_pushes do
      post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    end

    assert_response :created
    body = JSON.parse(response.body).fetch("borrow_request")
    assert_equal "accepted", body.fetch("status")
    assert_nil body.fetch("message")
    assert_equal "La coloc", body.dig("owner", "first_name")
    assert_empty sent
    request_id = body.fetch("id")

    get api_coloc_lending_path(@coloc), as: :json
    assert_response :success
    page = JSON.parse(response.body)
    item = page.fetch("items").find { |entry| entry.fetch("id") == item_id }
    assert_equal lea.id, item.dig("loan", "borrower", "id")
    assert_equal "La coloc", item.dig("owner", "first_name")

    sign_in(@owner)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id }, as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "déjà prêté"
    patch api_coloc_borrow_request_path(@coloc, request_id), params: { status: "returned" }, as: :json
    assert_response :forbidden

    sign_in(lea)
    patch api_coloc_borrow_request_path(@coloc, request_id), params: { status: "returned" }, as: :json
    assert_response :success
    get api_coloc_lending_path(@coloc), as: :json
    assert_response :success
    returned = JSON.parse(response.body).fetch("items").find { |entry| entry.fetch("id") == item_id }
    assert_nil returned.fetch("loan")
    assert LendingItem.exists?(item_id)
  end

  test "declines pending requests when an item becomes common" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    sign_in(lea)
    post api_coloc_borrow_requests_path(@coloc), params: { lending_item_id: item_id, message: "Demain" }, as: :json
    assert_response :created
    request_id = JSON.parse(response.body).dig("borrow_request", "id")

    sign_in(@owner)
    patch api_coloc_lending_item_path(@coloc, item_id),
      params: { name: "Perceuse", description: "Filaire", folder_id: @cuisine.id, owner_id: "common" },
      as: :json

    assert_response :success
    assert_nil LendingItem.find(item_id).owner_id
    assert_equal "declined", BorrowRequest.find(request_id).status
  end

  test "refuses an edit from someone who does not own the item" do
    item_id = create_item
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(lea)
    sign_in(lea)

    patch api_coloc_lending_item_path(@coloc, item_id),
      params: { name: "Pirate", description: "Non", folder_id: @cuisine.id },
      as: :json
    assert_response :forbidden
    assert_equal "Perceuse", LendingItem.find(item_id).name
  end

  private
    def create_user(email, first_name: "Ada")
      User.create!(
        email:,
        password: "secretpass",
        password_confirmation: "secretpass",
        first_name:,
        last_name: "Lovelace",
        date_of_birth: "1990-01-01"
      )
    end

    def sign_in(user)
      post api_session_path, params: { email: user.email, password: "secretpass" }, as: :json
      assert_response :success
    end

    def create_coloc
      post api_colocs_path, params: { name: "Les Lilas", address: "1 rue des Lilas" }, as: :json
      assert_response :created
      Coloc.find(JSON.parse(response.body).dig("coloc", "id"))
    end

    def item_params(photo:, name: "Perceuse", folder_id: @cuisine.id, owner_id: nil)
      params = { name:, description: "Filaire", folder_id:, photo: }
      params[:owner_id] = owner_id if owner_id
      params
    end

    def create_item
      post api_coloc_lending_items_path(@coloc),
        params: item_params(photo: png_file),
        headers: requested_with
      assert_response :created
      JSON.parse(response.body).dig("item", "id")
    end

    def requested_with
      { "X-Requested-With" => "XMLHttpRequest" }
    end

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

    def subscribe(user, endpoint)
      user.push_subscriptions.create!(endpoint:, p256dh: "key", auth: "secret")
    end

    def capture_pushes
      sent = []
      eigenclass = class << WebPush; self; end
      original = eigenclass.instance_method(:payload_send)
      eigenclass.define_method(:payload_send) { |**payload| sent << payload }
      yield
      sent
    ensure
      eigenclass.define_method(:payload_send, original) if eigenclass && original
    end

    def capture_push_error(error)
      eigenclass = class << WebPush; self; end
      original = eigenclass.instance_method(:payload_send)
      eigenclass.define_method(:payload_send) { |**| raise error }
      yield
    ensure
      eigenclass.define_method(:payload_send, original) if eigenclass && original
    end

    def push_response
      Struct.new(:body).new("push")
    end
end
