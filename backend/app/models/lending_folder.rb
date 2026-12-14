class LendingFolder < ApplicationRecord
  CATALOG = [
    "Cuisine",
    "Ménage",
    "Bricolage",
    "High-tech",
    "Jeux et loisirs",
    "Livres",
    "Vêtements",
    "Sport",
    "Jardin",
    "Décoration",
    "Bébé",
    "Autre"
  ].freeze

  belongs_to :coloc, optional: true
  belongs_to :parent, class_name: "LendingFolder", optional: true
  belongs_to :created_by, class_name: "User", optional: true
  has_many :children,
    class_name: "LendingFolder",
    foreign_key: :parent_id,
    dependent: :restrict_with_error,
    inverse_of: :parent
  has_many :lending_items, dependent: :restrict_with_error, inverse_of: :folder
  has_many :hides, class_name: "LendingFolderHide", dependent: :destroy, inverse_of: :lending_folder

  normalizes :name, with: ->(name) { normalize_name(name) }

  before_validation :assign_keys
  before_validation :assign_position, on: :create

  validates :name, presence: { message: "est obligatoire" }, length: { maximum: 40, message: "dépasse 40 caractères" }
  validate :shape
  validate :parent_allowed
  validate :sibling_name_available
  validate :system_locked, on: :update

  scope :visible_to, ->(coloc) {
    hidden = LendingFolderHide.where(coloc_id: coloc.id).select(:lending_folder_id)
    shared = where(coloc_id: nil).where.not(id: hidden)
    own = where(coloc_id: coloc.id, parent_id: nil).or(
      where(coloc_id: coloc.id).where.not(parent_id: nil).where.not(parent_id: hidden)
    )
    shared.or(own)
  }
  scope :ordered, -> { order(Arel.sql("CASE WHEN coloc_id IS NULL THEN 0 ELSE 1 END"), :position, :name) }

  def self.ensure_catalog!
    existing = where(coloc_id: nil).pluck(:name_key)
    CATALOG.each_with_index do |label, position|
      key = normalize_name(label).downcase
      next if existing.include?(key)

      create!(name: label, position:)
    rescue ActiveRecord::RecordNotUnique
      next
    end
  end

  def self.normalize_name(name)
    name.to_s.strip.gsub(/\s+/, " ")
  end

  def system?
    coloc_id.nil?
  end

  def api_json
    {
      id:,
      name:,
      parent_id:,
      system: system?,
      position:,
      created_by_id:
    }
  end

  def filled_for?(coloc)
    children.where(coloc_id: coloc.id).exists? || lending_items.where(coloc_id: coloc.id).exists?
  end

  def hide_from!(coloc, purge:)
    transaction do
      if purge
        children.where(coloc_id: coloc.id).find_each do |child|
          child.lending_items.find_each(&:destroy!)
          child.destroy!
        end
        lending_items.where(coloc_id: coloc.id).find_each(&:destroy!)
      end
      hides.create!(coloc:)
    end
  end

  def destroy_with_contents!
    transaction do
      children.find_each do |child|
        child.lending_items.find_each(&:destroy!)
        child.destroy!
      end
      lending_items.find_each(&:destroy!)
      destroy!
    end
  end

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_NAMES.fetch(attribute.to_sym) { super }
  end

  private

  ATTRIBUTE_NAMES = {
    name: "Le nom",
    parent: "Le dossier parent"
  }.freeze

  def assign_keys
    self.name_key = name.to_s.downcase
    self.coloc_key = coloc_id || 0
    self.parent_key = parent_id || 0
  end

  def assign_position
    return unless position.nil?

    self.position = 100 + LendingFolder.where(coloc_id:, parent_id:).count
  end

  def shape
    if coloc_id.nil?
      errors.add(:parent, "est interdit") if parent_id.present?
      errors.add(:base, "Un dossier système n'a pas de créateur") if created_by_id.present?
    elsif created_by_id.blank?
      errors.add(:base, "Le créateur est obligatoire")
    end
  end

  def parent_allowed
    return if parent_id.blank?

    found = parent
    if found.nil? || (found.coloc_id.present? && found.coloc_id != coloc_id)
      errors.add(:parent, "est introuvable")
      return
    end

    errors.add(:parent, "ne peut pas contenir de sous-dossier") if found.parent_id.present?
  end

  def sibling_name_available
    return if name_key.blank?

    if coloc_id.present? && parent_id.nil? && LendingFolder.exists?(coloc_id: nil, parent_id: nil, name_key:)
      errors.add(:name, "est déjà utilisé")
      return
    end

    scope = LendingFolder.where(coloc_key:, parent_key:, name_key:)
    scope = scope.where.not(id:) if persisted?
    errors.add(:name, "est déjà utilisé") if scope.exists?
  end

  def system_locked
    return unless coloc_id_in_database.nil?
    return unless will_save_change_to_name? || will_save_change_to_parent_id? || will_save_change_to_coloc_id? || will_save_change_to_created_by_id?

    errors.add(:base, "Ce dossier ne peut pas être modifié")
  end
end
