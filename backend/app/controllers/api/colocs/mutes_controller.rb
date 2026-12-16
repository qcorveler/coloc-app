module Api
  module Colocs
    class MutesController < ApplicationController
      include ColocScoped

      def create
        task = @coloc.tasks.find(params[:task_id])
        task.mutes.find_or_create_by!(user: Current.user)
        head :no_content
      end

      def destroy
        task = @coloc.tasks.find(params[:task_id])
        task.mutes.where(user: Current.user).delete_all
        head :no_content
      end
    end
  end
end
