module Passwords
  class RequestReset
    MESSAGE = "Si un compte existe pour cette adresse, un e-mail vient d'être envoyé."

    def self.call(email)
      normalized = email.to_s.strip.downcase
      user = User.find_by(email: normalized)
      deliver(user, normalized) if user
      MESSAGE
    end

    def self.deliver(user, email)
      unless configured?
        Rails.logger.warn("[password] Envoi non configuré")
        return
      end
      return if Rails.cache.read(cache_key(email))

      PasswordMailer.reset(user).deliver_later
      Rails.cache.write(cache_key(email), true, expires_in: 2.minutes)
    rescue StandardError => error
      raise if Rails.env.test?

      Rails.logger.warn("[password] #{error.class}")
    end
    private_class_method :deliver

    def self.configured?
      return ENV["SMTP_ADDRESS"].present? if Rails.env.production?

      true
    end

    def self.cache_key(email)
      "password-reset:#{email}"
    end
    private_class_method :cache_key
  end
end
