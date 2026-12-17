require "test_helper"

class TasksTest < ActionDispatch::IntegrationTest
  setup do
    https!
    @owner = create_user("owner@coloc.test", first_name: "Ada")
    sign_in(@owner)
    @coloc = create_coloc
  end

  test "expands a weekly task, keeps a completed occurrence, and lists today plus overdue" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)

    post api_coloc_tasks_path(@coloc), params: {
      title: " Poubelles ",
      notes: "Bac jaune",
      due_at: "2026-10-06T19:30",
      recurrence: "weekly",
      weekdays: [ 2 ],
      notify: true
    }, as: :json
    assert_response :created
    created = JSON.parse(response.body).fetch("task")
    task_id = created.fetch("id")
    assert_equal "Poubelles", created.fetch("title")
    assert_equal true, created.fetch("notify")
    assert_equal [ 2 ], created.fetch("weekdays")

    rows = tasks_between("2026-10-01", "2026-10-31")
    assert_equal [ "2026-10-06", "2026-10-13", "2026-10-20", "2026-10-27" ], rows.map { |row| row.fetch("occurrence_on") }
    assert rows.all? { |row| row.fetch("due_at").include?("T19:30:00") }
    assert rows.all? { |row| row.fetch("done") == false }
    assert rows.all? { |row| row.fetch("muted") == false }
    assert rows.all? { |row| row.fetch("color").present? }

    sign_in(bea)
    post api_coloc_task_completion_path(@coloc, task_id, occurrence: "2026-10-13"), as: :json
    assert_response :no_content
    post api_coloc_task_completion_path(@coloc, task_id, occurrence: "2026-10-13"), as: :json
    assert_response :no_content
    assert_equal 1, TaskCompletion.where(task_id:, occurrence_on: "2026-10-13").count

    done = tasks_between("2026-10-01", "2026-10-31").find { |row| row.fetch("occurrence_on") == "2026-10-13" }
    assert_equal true, done.fetch("done")
    assert_equal "Bea", done.dig("completed_by", "first_name")

    travel_to Time.zone.local(2026, 10, 20, 8, 0, 0) do
      get inbox_api_coloc_tasks_path(@coloc), as: :json
      assert_response :success
      inbox = JSON.parse(response.body).fetch("tasks")
      assert_equal [ "2026-10-06", "2026-10-20" ], inbox.map { |row| row.fetch("occurrence_on") }
      assert_equal true, inbox.first.fetch("overdue")
      assert_equal false, inbox.first.fetch("done")
      assert_equal false, inbox.last.fetch("done")
    end

    delete api_coloc_task_completion_path(@coloc, task_id, occurrence: "2026-10-13"), as: :json
    assert_response :no_content
    restored = tasks_between("2026-10-01", "2026-10-31").find { |row| row.fetch("occurrence_on") == "2026-10-13" }
    assert_equal false, restored.fetch("done")
    assert_nil restored.fetch("completed_by")
  end

  test "skips a muted member, ignores a finished occurrence, and drops the mute when they leave" do
    bea = create_user("bea@coloc.test", first_name: "Bea")
    @coloc.add_member(bea)
    task_id = create_bins
    sign_in(bea)
    post api_coloc_task_mute_path(@coloc, task_id), as: :json
    assert_response :no_content

    row = tasks_between("2026-10-01", "2026-10-31").find { |item| item.fetch("occurrence_on") == "2026-10-06" }
    assert_equal true, row.fetch("muted")

    sign_in(@owner)
    row = tasks_between("2026-10-01", "2026-10-31").find { |item| item.fetch("occurrence_on") == "2026-10-06" }
    assert_equal false, row.fetch("muted")

    post api_coloc_task_completion_path(@coloc, task_id, occurrence: "2026-10-06"), as: :json
    assert_response :no_content
    sign_in(bea)
    delete api_coloc_membership_path(@coloc, bea), as: :json
    assert_response :no_content
    assert_empty TaskMute.where(user: bea)
    assert_equal @owner, TaskCompletion.find_by!(task_id:, occurrence_on: "2026-10-06").user
  end

  test "places a biweekly task on every other matching weekday" do
    post api_coloc_tasks_path(@coloc), params: {
      title: "Courses",
      due_at: "2026-10-05T18:00",
      recurrence: "biweekly",
      weekdays: [ 1 ]
    }, as: :json
    assert_response :created

    dates = tasks_between("2026-10-01", "2026-11-02").map { |row| row.fetch("occurrence_on") }
    assert_equal [ "2026-10-05", "2026-10-19", "2026-11-02" ], dates
  end

  test "refuses tasks to someone who is not a member" do
    task_id = create_bins
    sign_in(create_user("guest@coloc.test"))

    get inbox_api_coloc_tasks_path(@coloc), as: :json
    assert_response :forbidden

    post api_coloc_tasks_path(@coloc), params: { title: "Intrusion", due_at: "2026-10-06T19:30" }, as: :json
    assert_response :forbidden

    post api_coloc_task_completion_path(@coloc, task_id, occurrence: "2026-10-06"), as: :json
    assert_response :forbidden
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

    def create_bins
      post api_coloc_tasks_path(@coloc), params: {
        title: "Poubelles",
        due_at: "2026-10-06T19:30",
        recurrence: "weekly",
        weekdays: [ 2 ]
      }, as: :json
      assert_response :created
      JSON.parse(response.body).dig("task", "id")
    end

    def tasks_between(from, to)
      get api_coloc_calendar_path(@coloc, from:, to:), as: :json
      assert_response :success
      JSON.parse(response.body).fetch("tasks")
    end
end
