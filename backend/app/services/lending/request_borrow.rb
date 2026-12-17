module Lending
  class RequestBorrow
    def self.call(item:, requester:, message:, path:)
      raise Error, "Cet objet est déjà prêté" if item.borrow_requests.exists?(status: "accepted")
      return save_entry(item.borrow_requests.new(requester:, status: "accepted")) if item.common?

      raise Error, "Tu ne peux pas emprunter ton propre objet" if item.owner_id == requester.id

      entry = item.borrow_requests.new(requester:, message: message.to_s, status: "pending")
      saved = save_entry(entry)
      Notify.call(
        user: item.owner,
        title: "Demande de prêt",
        body: "#{requester.first_name} voudrait emprunter #{item.name}",
        path:
      )
      saved
    end

    def self.save_entry(entry)
      entry.save!
      entry
    rescue ActiveRecord::RecordInvalid
      raise Error, entry.errors.full_messages.first
    rescue ActiveRecord::RecordNotUnique
      raise Error, entry.status == "accepted" ? "Cet objet est déjà prêté" : "Tu as déjà demandé cet objet"
    end
    private_class_method :save_entry
  end
end
