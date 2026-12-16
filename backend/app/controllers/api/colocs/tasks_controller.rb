module Api
  module Colocs
    class TasksController < ApplicationController
      include ColocScoped

      def inbox
        tasks = @coloc.tasks.includes(completions: :user).flat_map { |task| task.inbox_occurrences(Date.current) }
        tasks.sort_by! { |row| row[:due_at] }
        render json: { tasks: with_colors(tasks) }
      end

      def create
        task = @coloc.tasks.new(parsed_attributes)
        task.created_by = Current.user
        saved = false
        Task.transaction do
          saved = task.save
          raise ActiveRecord::Rollback unless saved

          apply_notify!(task)
        end
        save_task(task, saved, :created)
      rescue Calendar::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def update
        task = @coloc.tasks.find(params[:id])
        saved = false
        Task.transaction do
          task.assign_attributes(parsed_attributes)
          saved = task.save
          raise ActiveRecord::Rollback unless saved

          apply_notify!(task)
        end
        save_task(task, saved, :ok)
      rescue Calendar::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def destroy
        @coloc.tasks.find(params[:id]).destroy!
        head :no_content
      end

      private
        def save_task(task, saved, status)
          if saved
            render json: { task: task_json(task) }, status: status
          else
            render json: { errors: task.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def apply_notify!(task)
          return unless params.key?(:notify)

          if ActiveModel::Type::Boolean.new.cast(params[:notify])
            task.mutes.where(user: Current.user).delete_all
          else
            task.mutes.find_or_create_by!(user: Current.user)
          end
        end

        def with_colors(rows)
          colors = @coloc.memberships.pluck(:user_id, :color).to_h
          rows.map do |row|
            created_by_id = row.delete(:created_by_id)
            row.merge(color: colors[created_by_id])
          end
        end

        def parsed_attributes
          recurrence = params[:recurrence].presence || "none"
          {
            title: params[:title],
            notes: params[:notes],
            due_at: parse_due,
            recurrence:,
            weekdays: %w[weekly biweekly].include?(recurrence) ? weekday_mask : 0,
            until_on: parse_until
          }
        end

        def parse_due
          raise Calendar::Error, "L'échéance est obligatoire" if params[:due_at].blank?

          time = Time.zone.parse(params[:due_at].to_s)
          raise Calendar::Error, "L'échéance est invalide" if time.nil?

          time
        end

        def parse_until
          return if params[:until_on].blank?

          Date.iso8601(params[:until_on].to_s)
        rescue Date::Error
          raise Calendar::Error, "La date de fin est invalide"
        end

        def weekday_mask
          days = Array(params[:weekdays]).map(&:to_i)
          raise Calendar::Error, "Les jours choisis sont invalides" if days.any? { |day| !day.between?(1, 7) }

          days.uniq.sum { |day| Task.bit_for(day) }
        end

        def task_json(task)
          {
            id: task.id,
            title: task.title,
            notes: task.notes,
            due_at: task.due_at.iso8601,
            recurrence: task.recurrence,
            weekdays: task.weekday_numbers,
            until_on: task.until_on&.iso8601,
            notify: task.mutes.where(user: Current.user).none?
          }
        end
    end
  end
end
