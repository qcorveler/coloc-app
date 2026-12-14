module Api
  module Colocs
    class LendingsController < ApplicationController
      include ColocScoped
      include LendingCatalog

      def show
        host = request.base_url
        folders = LendingFolder.visible_to(@coloc).ordered
        items = @coloc.lending_items
          .includes(owner: { avatar_attachment: :blob }, borrow_requests: { requester: { avatar_attachment: :blob } })
          .with_attached_photo
          .order(:name)
        active = items.flat_map(&:borrow_requests).select { |entry| %w[pending accepted].include?(entry.status) }

        render json: {
          folders: folders.map(&:api_json),
          members: @coloc.detail(host:)[:members],
          items: items.map { |item| item.api_json(viewer: Current.user, host:) },
          incoming_requests: active.select { |entry| entry.lending_item.owner_id == Current.user.id }.map { |entry| entry.api_json(host:) },
          outgoing_requests: active.select { |entry| entry.requester_id == Current.user.id }.map { |entry| entry.api_json(host:) }
        }
      end
    end
  end
end
