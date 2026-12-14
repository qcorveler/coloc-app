module Lending
  class Respond
    DECISIONS = %w[accepted declined returned].freeze

    def self.call(request:, actor:, decision:, path:)
      raise Error, "Cette réponse n'est pas reconnue" unless DECISIONS.include?(decision)

      case decision
      when "accepted" then accept(request, actor, path)
      when "declined" then decline(request, actor, path)
      else return_item(request, actor)
      end
    end

    def self.accept(request, actor, path)
      item = request.lending_item
      BorrowRequest.transaction do
        request.lock!
        item.lock!
        raise Forbidden, "Accès refusé" unless item.owner_id == actor.id
        raise Error, "Cette demande n'est plus en attente" unless request.status == "pending"
        raise Error, "Cet objet est déjà prêté" if item.borrow_requests.where(status: "accepted").exists?

        request.update!(status: "accepted")
        item.borrow_requests.where(status: "pending").where.not(id: request.id).find_each do |other|
          other.update!(status: "declined")
        end
      end
      Notify.call(
        user: request.requester,
        title: "Prêt accepté",
        body: "#{actor.first_name} accepte de te prêter #{item.name}",
        path:
      )
      request
    rescue ActiveRecord::RecordNotUnique
      raise Error, "Cet objet est déjà prêté"
    end
    private_class_method :accept

    def self.decline(request, actor, path)
      item = request.lending_item
      BorrowRequest.transaction do
        request.lock!
        raise Forbidden, "Accès refusé" unless item.owner_id == actor.id
        raise Error, "Cette demande n'est plus en attente" unless request.status == "pending"

        request.update!(status: "declined")
      end
      Notify.call(
        user: request.requester,
        title: "Prêt refusé",
        body: "#{actor.first_name} ne peut pas te prêter #{item.name}",
        path:
      )
      request
    end
    private_class_method :decline

    def self.return_item(request, actor)
      item = request.lending_item
      BorrowRequest.transaction do
        request.lock!
        unless item.owner_id == actor.id || request.requester_id == actor.id
          raise Forbidden, "Accès refusé"
        end
        raise Error, "Cet objet n'est pas prêté" unless request.status == "accepted"

        request.update!(status: "returned")
      end
      request
    end
    private_class_method :return_item
  end
end
