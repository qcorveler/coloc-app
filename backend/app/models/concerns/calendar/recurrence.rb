module Calendar
  module Recurrence
    extend ActiveSupport::Concern

    RECURRENCES = %w[none daily weekly biweekly monthly].freeze

    included do
      validates :recurrence, inclusion: { in: RECURRENCES, message: "n'est pas reconnue" }
      validate :recurrence_weekdays_known
      validate :recurrence_weekdays_present
      validate :recurrence_includes_anchor
      validate :recurrence_until_after_anchor
    end

    class_methods do
      def bit_for(cwday)
        1 << (cwday.to_i - 1)
      end
    end

    def recurring?
      recurrence != "none"
    end

    def weekday_numbers
      (1..7).select { |day| weekdays.to_i.anybits?(self.class.bit_for(day)) }
    end

    def occurs_on?(date)
      anchor = recurrence_anchor
      return false if anchor.blank? || date < anchor.to_date
      return false if until_on.present? && date > until_on

      case recurrence
      when "none" then date == anchor.to_date
      when "daily" then true
      when "weekly" then weekday_match?(date)
      when "biweekly" then weekday_match?(date) && ((date - anchor.to_date).to_i / 7).even?
      when "monthly" then date.day == anchor.to_date.day
      else false
      end
    end

    def occurrence_dates_between(from, to)
      anchor = recurrence_anchor
      return [] if anchor.blank?

      range_start = [ anchor.to_date, from ].max
      range_end = [ to, until_on ].compact.min
      return [] if range_start > range_end
      if recurrence == "none"
        date = anchor.to_date
        return date.between?(range_start, range_end) ? [ date ] : []
      end

      date = range_start
      dates = []
      while date <= range_end
        dates << date if occurs_on?(date)
        date += 1
      end
      dates
    end

    private
      def weekday_match?(date)
        weekdays.to_i.anybits?(self.class.bit_for(date.cwday))
      end

      def recurrence_weekdays_known
        return if weekdays.to_i.between?(0, 127)

        errors.add(:weekdays, "sont invalides")
      end

      def recurrence_weekdays_present
        return unless weekly_span?
        return if weekdays.to_i.positive?

        errors.add(:weekdays, "doivent indiquer au moins un jour")
      end

      def recurrence_includes_anchor
        anchor = recurrence_anchor
        return unless weekly_span? && anchor.present?
        return if weekdays.to_i.anybits?(self.class.bit_for(anchor.to_date.cwday))

        errors.add(:weekdays, "doivent inclure le jour de début")
      end

      def recurrence_until_after_anchor
        anchor = recurrence_anchor
        return if until_on.blank? || anchor.blank? || until_on >= anchor.to_date

        errors.add(:until_on, "doit être après le début")
      end

      def weekly_span?
        recurrence.in?(%w[weekly biweekly])
      end
  end
end
