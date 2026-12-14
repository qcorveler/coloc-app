module Api
  module Colocs
    class BorrowRequestsController < ApplicationController
      include ColocScoped
      include LendingCatalog

      def create
        item = @coloc.lending_items.find(params[:lending_item_id])
        entry = Lending::RequestBorrow.call(
          item:,
          requester: Current.user,
          message: params[:message],
          path: lending_path
        )
        render json: { borrow_request: entry.api_json(host: request.base_url) }, status: :created
      rescue ActiveRecord::RecordNotFound
        render json: { errors: [ "Cet objet est introuvable" ] }, status: :not_found
      rescue Lending::Forbidden => error
        render json: { error: error.message }, status: :forbidden
      rescue Lending::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def update
        entry = BorrowRequest.joins(:lending_item).where(lending_items: { coloc_id: @coloc.id }).find(params[:id])
        Lending::Respond.call(request: entry, actor: Current.user, decision: params[:status].to_s, path: lending_path)
        render json: { borrow_request: entry.api_json(host: request.base_url) }
      rescue Lending::Forbidden => error
        render json: { error: error.message }, status: :forbidden
      rescue Lending::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end
    end
  end
end
