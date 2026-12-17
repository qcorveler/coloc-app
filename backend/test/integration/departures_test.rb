require "test_helper"

class DeparturesTest < ActionDispatch::IntegrationTest
  setup do
    https!
    @owner = create_user("owner@coloc.test", first_name: "Ada")
    sign_in(@owner)
    @coloc = create_coloc
  end

  test "lets any member remove someone and refuses outsiders" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)
    outsider = create_user("out@coloc.test", first_name: "Kim")
    sign_in(outsider)

    get departure_api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :forbidden
    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :forbidden
    assert @coloc.memberships.exists?(user: bea)

    sign_in(@owner)
    get departure_api_coloc_membership_path(@coloc, outsider), as: :json
    assert_response :not_found

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :no_content
    assert_not @coloc.memberships.exists?(user: bea)

    sign_in(bea)
    get api_coloc_path(@coloc), as: :json
    assert_response :forbidden
  end

  test "replaces or removes the person on each tour" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    noam = create_user("noam@coloc.test", first_name: "Noam")
    lea = create_user("lea@coloc.test", first_name: "Léa")
    @coloc.add_member(bea)
    @coloc.add_member(noam)
    @coloc.add_member(lea)
    kept = create_rotation("Ménage", [ @owner.id, bea.id, noam.id ])
    swapped = create_rotation("Courses", [ @owner.id, bea.id ])
    solo = create_rotation("Plantes", [ bea.id ])
    full = create_rotation("Complet", [ @owner.id, bea.id, noam.id, lea.id ])

    sign_in(noam)
    get departure_api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :success
    preview = JSON.parse(response.body).fetch("departure")
    assert_equal "Bea", preview.dig("user", "first_name")
    courses = preview.fetch("rotations").find { |row| row.fetch("title") == "Courses" }
    candidate_ids = courses.fetch("candidates").map { |person| person.fetch("id") }
    assert_includes candidate_ids, lea.id
    assert_not_includes candidate_ids, @owner.id
    assert_not_includes candidate_ids, bea.id
    plantes = preview.fetch("rotations").find { |row| row.fetch("title") == "Plantes" }
    assert_equal true, plantes.fetch("sole_member")
    assert_includes plantes.fetch("candidates").map { |person| person.fetch("id") }, lea.id
    complet = preview.fetch("rotations").find { |row| row.fetch("title") == "Complet" }
    assert_empty complet.fetch("candidates")

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "situation a changé"
    assert @coloc.memberships.exists?(user: bea)

    delete api_coloc_membership_path(@coloc, bea), params: {
      rotations: [
        { id: kept, action: "remove" },
        { id: swapped, action: "replace", user_id: @owner.id },
        { id: solo, action: "remove" },
        { id: full, action: "remove" }
      ]
    }, as: :json
    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).fetch("errors").join, "pas déjà sur ce tour"
    assert_equal [ @owner.id, bea.id ], RotationMember.where(rotation_id: swapped).order(:position).pluck(:user_id)

    delete api_coloc_membership_path(@coloc, bea), params: {
      rotations: [
        { id: kept, action: "remove" },
        { id: swapped, action: "replace", user_id: lea.id },
        { id: solo, action: "remove" },
        { id: full, action: "remove" }
      ]
    }, as: :json
    assert_response :no_content
    assert_equal [ @owner.id, noam.id ], RotationMember.where(rotation_id: kept).order(:position).pluck(:user_id)
    assert_equal [ [ @owner.id, 0 ], [ lea.id, 1 ] ], RotationMember.where(rotation_id: swapped).order(:position).pluck(:user_id, :position)
    assert_not Rotation.exists?(solo)
  end

  test "closes open loans before removing owned items" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)
    drill = add_item(@owner, "Perceuse")
    lamp = add_item(bea, "Lampe")
    book = add_item(bea, "Livre")
    hammer = add_item(@owner, "Marteau")
    borrowed = drill.borrow_requests.create!(requester: bea, status: "accepted")
    lent = lamp.borrow_requests.create!(requester: @owner, status: "accepted")
    pending = hammer.borrow_requests.create!(requester: bea, status: "pending", message: "Demain")

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :unprocessable_entity
    assert_equal "accepted", borrowed.reload.status
    assert @coloc.memberships.exists?(user: bea)

    delete api_coloc_membership_path(@coloc, bea), params: {
      returned_borrow_ids: [ borrowed.id ],
      returned_loan_ids: [ lent.id ]
    }, as: :json
    assert_response :no_content
    assert_equal "returned", borrowed.reload.status
    assert_equal "declined", pending.reload.status
    assert LendingItem.exists?(drill.id)
    assert_not LendingItem.exists?(lamp.id)
    assert_not LendingItem.exists?(book.id)
    assert_not BorrowRequest.exists?(lent.id)
  end

  test "deletes events that warn nobody else" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)

    post api_coloc_events_path(@coloc), params: event_params("Série", remind_user_ids: [ bea.id ]), as: :json
    assert_response :created
    series_id = JSON.parse(response.body).dig("event", "id")

    sign_in(bea)
    patch api_coloc_event_path(@coloc, series_id, occurrence: "2026-10-20"), params: {
      title: "Série spéciale",
      all_day: true,
      starts_at: "2026-10-20",
      ends_at: "2026-10-20",
      recurrence: "weekly",
      weekdays: [ 2 ]
    }, as: :json
    assert_response :success

    post api_coloc_events_path(@coloc), params: event_params("Privé"), as: :json
    assert_response :created
    private_id = JSON.parse(response.body).dig("event", "id")
    post api_coloc_events_path(@coloc), params: event_params("Partagé", remind_user_ids: [ @owner.id ]), as: :json
    assert_response :created
    shared_id = JSON.parse(response.body).dig("event", "id")
    post api_coloc_events_path(@coloc), params: event_params("Abonnement"), as: :json
    assert_response :created
    subscribed_id = JSON.parse(response.body).dig("event", "id")

    sign_in(@owner)
    post api_coloc_event_reminder_path(@coloc, subscribed_id), as: :json
    assert_response :no_content
    get departure_api_coloc_membership_path(@coloc, bea), as: :json
    titles = JSON.parse(response.body).dig("departure", "events").map { |event| event.fetch("title") }
    assert_equal [ "Privé" ], titles

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :no_content
    assert_not Event.exists?(private_id)
    assert Event.exists?(shared_id)
    assert Event.exists?(subscribed_id)
    assert Event.exists?(series_id)
    assert Event.exists?(replaces_event_id: series_id, title: "Série spéciale")
    assert_empty EventReminder.where(user: bea)
    assert EventReminder.exists?(event_id: shared_id, user: @owner)
    assert EventReminder.exists?(event_id: subscribed_id, user: @owner, source: "subscribed")
  end

  test "opens folders and reminders once their creator has left" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    noam = create_user("noam@coloc.test", first_name: "Noam")
    @coloc.add_member(bea)
    @coloc.add_member(noam)

    post api_coloc_events_path(@coloc), params: event_params("Poubelles", remind_user_ids: [ bea.id ]), as: :json
    assert_response :created
    event_id = JSON.parse(response.body).dig("event", "id")

    sign_in(bea)
    patch api_coloc_event_path(@coloc, event_id), params: event_params("Poubelles", remind_user_ids: [ bea.id ]), as: :json
    assert_response :forbidden
    post api_coloc_lending_folders_path(@coloc), params: { name: "Atelier" }, as: :json
    assert_response :created
    folder_id = JSON.parse(response.body).dig("folder", "id")

    sign_in(@owner)
    patch api_coloc_lending_folder_path(@coloc, folder_id), params: { name: "Cave" }, as: :json
    assert_response :forbidden
    delete api_coloc_membership_path(@coloc, @owner), as: :json
    assert_response :no_content

    sign_in(bea)
    patch api_coloc_event_path(@coloc, event_id), params: event_params("Poubelles", remind_user_ids: [ bea.id ]), as: :json
    assert_response :success
    assert_equal [ bea.id ], JSON.parse(response.body).dig("event", "remind_user_ids")
    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :no_content

    sign_in(noam)
    patch api_coloc_lending_folder_path(@coloc, folder_id), params: { name: "Cave" }, as: :json
    assert_response :success
    assert_equal "Cave", LendingFolder.find(folder_id).name
  end

  test "requires the common loans to be returned and keeps the items" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)
    vacuum = add_item(nil, "Aspirateur")
    loan = vacuum.borrow_requests.create!(requester: bea, status: "accepted")

    get departure_api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :success
    preview = JSON.parse(response.body).fetch("departure")
    assert_equal "La coloc", preview.dig("borrowed", 0, "owner_name")
    assert_empty preview.fetch("owned_items")

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :unprocessable_entity
    assert_equal "accepted", loan.reload.status
    assert @coloc.memberships.exists?(user: bea)

    delete api_coloc_membership_path(@coloc, bea), params: { returned_borrow_ids: [ loan.id ] }, as: :json
    assert_response :no_content
    assert_equal "returned", loan.reload.status
    assert LendingItem.exists?(vacuum.id)
    assert_nil vacuum.reload.owner_id
  end

  test "keeps tasks and drops the mute" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)
    sign_in(bea)
    post api_coloc_tasks_path(@coloc), params: {
      title: "Courses",
      due_at: "2026-10-06T19:30",
      recurrence: "none"
    }, as: :json
    assert_response :created
    task_id = JSON.parse(response.body).dig("task", "id")
    post api_coloc_task_mute_path(@coloc, task_id), as: :json
    assert_response :no_content

    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :no_content
    assert_equal bea.id, Task.find(task_id).created_by_id
    assert_empty TaskMute.where(user: bea)
  end

  private
    def create_user(email, first_name:)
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

    def create_rotation(title, member_ids)
      post api_coloc_rotations_path(@coloc), params: {
        title:,
        starts_on: "2026-10-05",
        turn_days: 7,
        offset_days: 0,
        member_ids:
      }, as: :json
      assert_response :created
      JSON.parse(response.body).dig("rotation", "id")
    end

    def add_item(owner, name)
      LendingFolder.ensure_catalog!
      folder = LendingFolder.find_by!(name: "Cuisine", coloc_id: nil)
      LendingItem.create!(coloc: @coloc, owner:, folder:, name:, description: "À prêter")
    end

    def event_params(title, remind_user_ids: nil)
      params = {
        title:,
        all_day: true,
        starts_at: "2026-10-06",
        ends_at: "2026-10-06",
        recurrence: "weekly",
        weekdays: [ 2 ]
      }
      params[:remind_user_ids] = remind_user_ids if remind_user_ids
      params
    end
end
