class PasswordMailer < ApplicationMailer
  def reset(user)
    @user = user
    @url = reset_url(user)
    mail(to: user.email, subject: "Réinitialise ton mot de passe", from: self.class.sender)
  end

  def self.sender
    ENV["MAILER_FROM"].presence || "Honker <noreply@localhost>"
  end

  private
    def reset_url(user)
      token = CGI.escape(user.generate_token_for(:password_reset))
      "#{frontend_origin}/reinitialiser-mot-de-passe?token=#{token}"
    end

    def frontend_origin
      ENV["FRONTEND_URL"].presence&.delete_suffix("/") || "http://localhost:5173"
    end
end
