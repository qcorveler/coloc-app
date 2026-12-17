module Api
  module Colocs
    class MembershipsController < ApplicationController
      include ColocScoped

      def departure
        render json: { departure: Memberships::Remove.preview(coloc: @coloc, user: target_user) }
      end

      def destroy
        Memberships::Remove.call(
          coloc: @coloc,
          user: target_user,
          rotations: rotation_decisions,
          returned_borrow_ids: Array(params[:returned_borrow_ids]),
          returned_loan_ids: Array(params[:returned_loan_ids])
        )
        head :no_content
      rescue Memberships::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      private
        def target_user
          @coloc.users.find(params[:user_id])
        end

        def rotation_decisions
          Array(params[:rotations]).map do |entry|
            {
              id: entry[:id],
              action: entry[:action],
              user_id: entry[:user_id]
            }
          end
        end
    end
  end
end
