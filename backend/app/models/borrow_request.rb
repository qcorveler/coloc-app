class BorrowRequest < ApplicationRecord
  STATUSES = %w[pending accepted declined returned].freeze

  belongs_to :lending_item, inverse_of: :borrow_requests
  belongs_to :requester, class_name: "User", inverse_of: :borrow_requests

  normalizes :message, with: ->(message) { message.strip.presence }

  validates :status, inclusion: { in: STATUSES, message: "n'est pas reconnu" }
  validates :message, length: { maximum: 280, message: "dépasse 280 caractères" }, allow_nil: true
  validate :one_pending_request, on: :create

  def summary_json
    { id:, status:, message: }
  end

  def pending_json(host:)
    summary_json.merge(requester: requester.lending_person(host))
  end

  def loan_json(host:)
    { id:, status:, borrower: requester.lending_person(host) }
  end

  def api_json(host:)
    {
      id:,
      status:,
      message:,
      item_id: lending_item_id,
      item_name: lending_item.name,
      requester: requester.lending_person(host),
      owner: lending_item.owner.lending_person(host)
    }
  end

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_NAMES.fetch(attribute.to_sym) { super }
  end

  private

  ATTRIBUTE_NAMES = {
    status: "Le statut",
    message: "Le message"
  }.freeze

  def one_pending_request
    return unless status == "pending"
    return unless BorrowRequest.exists?(lending_item_id:, requester_id:, status: "pending")

    errors.add(:base, "Tu as déjà demandé cet objet")
  end
end
