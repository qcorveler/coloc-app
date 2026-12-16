module Api
  module Colocs
    class CompletionsController < ApplicationController
      include ColocScoped

      def create
        task = @coloc.tasks.find(params[:task_id])
        task.complete!(Current.user, occurrence_date(task))
        head :no_content
      rescue Calendar::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def destroy
        task = @coloc.tasks.find(params[:task_id])
        task.uncomplete!(occurrence_date(task))
        head :no_content
      rescue Calendar::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      private
        def occurrence_date(task)
          date = Date.iso8601(params[:occurrence].to_s)
          raise Calendar::Error, "Cette occurrence est introuvable" unless task.occurs_on?(date)

          date
        rescue Date::Error
          raise Calendar::Error, "Cette occurrence est introuvable"
        end
    end
  end
end
