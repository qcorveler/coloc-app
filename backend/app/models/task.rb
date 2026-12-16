class Task < ApplicationRecord
  include Calendar::Recurrence

  belongs_to :coloc
  belongs_to :created_by, class_name: "User", optional: true
  has_many :completions, class_name: "TaskCompletion", dependent: :destroy
  has_many :mutes, class_name: "TaskMute", dependent: :destroy

  normalizes :title, with: ->(title) { title.strip }
  normalizes :notes, with: ->(notes) { notes.strip.presence }

  validates :title, presence: { message: "est obligatoire" }, length: { maximum: 80, message: "est trop long (80 caractères maximum)" }
  validates :notes, length: { maximum: 2000, message: "est trop longue (2000 caractères maximum)" }, allow_nil: true
  validates :due_at, presence: { message: "est obligatoire" }

  def recurrence_anchor
    due_at
  end

  def due_on(date)
    clock = due_at.in_time_zone
    Time.zone.local(date.year, date.month, date.day, clock.hour, clock.min, clock.sec)
  end

  def complete!(user, date)
    completions.create!(occurrence_on: date, user:, completed_at: Time.current)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    existing = completions.find_by(occurrence_on: date)
    raise unless existing

    existing
  end

  def uncomplete!(date)
    completions.where(occurrence_on: date).delete_all
  end

  def inbox_occurrences(today)
    return [] if due_at.blank?

    done_on = completions.index_by(&:occurrence_on)
    occurrence_dates_between(due_at.to_date, today).filter_map do |date|
      completion = done_on[date]
      next if date < today && completion

      occurrence_json(date, completion, today:)
    end
  end

  def occurrences_between(from, to, viewer:)
    done_on = completions.index_by(&:occurrence_on)
    muted = viewer.present? && mutes.any? { |mute| mute.user_id == viewer.id }
    occurrence_dates_between(from, to).map do |date|
      occurrence_json(date, done_on[date], today: Date.current).merge(
        notes:,
        recurring: recurring?,
        recurrence:,
        weekdays: weekday_numbers,
        until_on: until_on&.iso8601,
        series_due_at: due_at.iso8601,
        series_title: title,
        series_notes: notes,
        muted:
      )
    end
  end

  def self.human_attribute_name(attribute, options = {})
    ATTRIBUTE_NAMES.fetch(attribute.to_sym) { super }
  end

  private
    ATTRIBUTE_NAMES = {
      title: "Le titre",
      notes: "Les notes",
      due_at: "L'échéance",
      weekdays: "Les jours",
      until_on: "La date de fin",
      recurrence: "La répétition"
    }.freeze

    def occurrence_json(date, completion, today:)
      {
        id:,
        occurrence_on: date.iso8601,
        title:,
        due_at: due_on(date).iso8601,
        done: completion.present?,
        overdue: date < today,
        created_by_id:,
        completed_by: completion&.user && {
          id: completion.user_id,
          first_name: completion.user.first_name
        }
      }
    end
end
