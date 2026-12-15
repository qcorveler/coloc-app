require "test_helper"

class PasswordsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    https!
    ActionMailer::Base.deliveries.clear
    @user = User.create!(
      email: "ada@coloc.test",
      password: "secretpass",
      password_confirmation: "secretpass",
      first_name: "Ada",
      last_name: "Lovelace",
      date_of_birth: "1990-12-10"
    )
  end

  test "unknown address sends nothing and uses the same message" do
    assert_no_enqueued_emails do
      post api_password_path, params: { email: "inconnu@coloc.test" }, as: :json
    end

    assert_response :success
    assert_equal notice, JSON.parse(response.body).fetch("message")
    assert_empty ActionMailer::Base.deliveries
  end

  test "known address sends a reset link" do
    perform_enqueued_jobs do
      post api_password_path, params: { email: "Ada@Coloc.test" }, as: :json
    end

    assert_response :success
    assert_equal notice, JSON.parse(response.body).fetch("message")
    assert_equal 1, ActionMailer::Base.deliveries.size
    mail = ActionMailer::Base.deliveries.last
    assert_equal [ "ada@coloc.test" ], mail.to
    assert_includes mail.text_part.body.to_s, "/reinitialiser-mot-de-passe?token="
  end

  test "reset replaces the password, drops sessions, and rejects the used token" do
    post api_session_path, params: { email: @user.email, password: "secretpass" }, as: :json
    assert_response :success
    token = @user.generate_token_for(:password_reset)

    put api_password_path, params: {
      token:,
      password: "nouveaupass",
      password_confirmation: "nouveaupass"
    }, as: :json

    assert_response :no_content
    assert_empty @user.sessions
    assert @user.reload.authenticate("nouveaupass")
    assert_not @user.authenticate("secretpass")

    get api_session_path, as: :json
    assert_response :unauthorized

    post api_session_path, params: { email: @user.email, password: "secretpass" }, as: :json
    assert_response :unauthorized

    post api_session_path, params: { email: @user.email, password: "nouveaupass" }, as: :json
    assert_response :success

    put api_password_path, params: {
      token:,
      password: "encoreunautre",
      password_confirmation: "encoreunautre"
    }, as: :json
    assert_response :unprocessable_entity
    assert_equal [ "Ce lien n'est plus valable." ], JSON.parse(response.body).fetch("errors")
  end

  test "expired token is rejected" do
    token = @user.generate_token_for(:password_reset)

    travel 31.minutes do
      put api_password_path, params: {
        token:,
        password: "nouveaupass",
        password_confirmation: "nouveaupass"
      }, as: :json
    end

    assert_response :unprocessable_entity
    assert_equal [ "Ce lien n'est plus valable." ], JSON.parse(response.body).fetch("errors")
    assert @user.reload.authenticate("secretpass")
  end

  test "reset rejects a short password" do
    put api_password_path, params: {
      token: @user.generate_token_for(:password_reset),
      password: "court",
      password_confirmation: "court"
    }, as: :json

    assert_response :unprocessable_entity
    assert JSON.parse(response.body).fetch("errors").any? { |error| error.include?("mot de passe") }
    assert @user.reload.authenticate("secretpass")
  end

  private
    def notice
      "Si un compte existe pour cette adresse, un e-mail vient d'être envoyé."
    end
end
