module Notifications
  class Trial
    TITLE = "Essai Honker"
    BODY = "Si tu vois ce message, cet appareil peut recevoir les notifications."

    MESSAGES = {
      "missing_keys" => "Les clés VAPID sont absentes sur le serveur.",
      "no_subscription" => "Aucun abonnement n'est enregistré pour ton compte.",
      "sent" => "Notification d'essai envoyée.",
      "gone" => "Le service push a refusé l'abonnement. Il a été supprimé.",
      "transient" => "Échec temporaire : le service push n'a pas accepté l'envoi.",
      "permanent" => "Le service push a refusé le message définitivement."
    }.freeze

    def self.call(user)
      return result("missing_keys") if vapid_missing?

      subscriptions = user.push_subscriptions.to_a
      return result("no_subscription") if subscriptions.empty?

      counts = Hash.new(0)
      subscriptions.each do |subscription|
        counts[subscription.deliver(title: TITLE, body: BODY, path: "/")] += 1
      end
      result(status_for(counts))
    end

    def self.vapid_missing?
      config = Rails.application.config.x.web_push
      config.public_key.blank? || config.private_key.blank?
    end

    def self.status_for(counts)
      return "sent" if counts[:sent].positive?
      return "transient" if counts[:transient].positive?
      return "gone" if counts[:gone].positive?
      return "permanent" if counts[:permanent].positive?

      "transient"
    end

    def self.result(status)
      { status:, message: MESSAGES.fetch(status) }
    end

    private_class_method :vapid_missing?, :status_for, :result
  end
end
