class LendingItem < ApplicationRecord
  include CompressesImage

  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze

  belongs_to :coloc, inverse_of: :lending_items
  belongs_to :owner, class_name: "User", optional: true, inverse_of: :lending_items
  belongs_to :folder, class_name: "LendingFolder", foreign_key: :lending_folder_id, inverse_of: :lending_items
  has_many :borrow_requests, dependent: :destroy, inverse_of: :lending_item
  has_one_attached :photo
  compresses_image :photo, max_edge: Images::Compress::PHOTO_MAX_EDGE

  normalizes :name, with: ->(name) { name.strip }
  normalizes :description, with: ->(description) { description.strip }

  validates :name, presence: { message: "est obligatoire" }, length: { maximum: 80, message: "dépasse 80 caractères" }
  validates :description, presence: { message: "est obligatoire" }, length: { maximum: 500, message: "dépasse 500 caractères" }
  validate :acceptable_photo
  validate :folder_in_coloc
  validate :owner_in_coloc
  before_update :decline_pending_when_becoming_common

  def common?
    owner_id.nil?
  end

  def owner_json(host)
    return { id: nil, first_name: "La coloc", avatar_url: nil } if common?

    owner.lending_person(host)
  end

  def api_json(viewer:, host:)
    accepted = borrow_requests.find { |entry| entry.status == "accepted" }
    mine = borrow_requests.find { |entry| entry.requester_id == viewer.id && entry.status == "pending" }
    {
      id:,
      name:,
      description:,
      photo_url: photo_url(host),
      folder_id: lending_folder_id,
      owner: owner_json(host),
      loan: accepted&.loan_json(host:),
      my_request: mine&.summary_json,
      pending_requests: owner_id == viewer.id ? pending_requests_json(host) : []
    }
  end

  def photo_url(host)
    return unless photo.attached?

    Rails.application.routes.url_helpers.rails_representation_url(
      photo.variant(resize_to_limit: [ 1600, 1600 ]),
      host: host
    )
  end

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_NAMES.fetch(attribute.to_sym) { super }
  end

  private

  ATTRIBUTE_NAMES = {
    name: "Le nom",
    description: "La description",
    photo: "La photo",
    folder: "Le dossier",
    owner: "Le propriétaire"
  }.freeze

  def decline_pending_when_becoming_common
    return unless will_save_change_to_owner_id? && owner_id.nil?

    borrow_requests.where(status: "pending").find_each do |request|
      request.update!(status: "declined")
    end
  end

  def pending_requests_json(host)
    borrow_requests.select { |entry| entry.status == "pending" }.map { |entry| entry.pending_json(host:) }
  end

  def acceptable_photo
    return unless photo.attached?

    unless PHOTO_TYPES.include?(photo.blob.content_type)
      errors.add(:photo, "doit être une image jpeg, png ou webp")
    end

    return if photo.blob.byte_size <= 5.megabytes

    errors.add(:photo, "est trop volumineuse (5 Mo maximum)")
  end

  def folder_in_coloc
    return if folder.blank? || coloc_id.blank?
    return if folder.coloc_id.nil? || folder.coloc_id == coloc_id

    errors.add(:folder, "est introuvable")
  end

  def owner_in_coloc
    return if owner.blank? || coloc.blank?
    return if coloc.memberships.exists?(user_id: owner_id)

    errors.add(:owner, "ne fait pas partie de la coloc")
  end
end
