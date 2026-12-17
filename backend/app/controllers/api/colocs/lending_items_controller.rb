module Api
  module Colocs
    class LendingItemsController < ApplicationController
      include ColocScoped
      include LendingCatalog

      def create
        item = @coloc.lending_items.new(item_attributes)
        assign_owner(item)
        assign_folder(item)
        save_item(item, :created)
      rescue Lending::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def update
        item = @coloc.lending_items.find(params[:id])
        return forbid unless manageable?(item)

        item.assign_attributes(item_attributes)
        assign_owner(item)
        assign_folder(item)
        save_item(item, :ok)
      rescue Lending::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def destroy
        item = @coloc.lending_items.find(params[:id])
        return forbid unless manageable?(item)

        item.destroy!
        head :no_content
      end

      private
        def save_item(item, status)
          if item.save
            render json: { item: item.api_json(viewer: Current.user, host: request.base_url) }, status:
          else
            render json: { errors: item.errors.full_messages }, status: :unprocessable_entity
          end
        end

        def item_attributes
          permitted = params.permit(:name, :description, :photo)
          permitted[:name] = permitted[:name].to_s if permitted.key?(:name)
          permitted[:description] = permitted[:description].to_s if permitted.key?(:description)
          permitted.delete(:photo) if permitted[:photo].blank?
          permitted
        end

        def manageable?(item)
          item.common? || item.owner_id == Current.user.id
        end

        def assign_owner(item)
          if params[:owner_id].to_s == "common"
            item.owner = nil
            return
          end

          if params[:owner_id].blank?
            item.owner = Current.user if item.owner_id.blank?
            return
          end

          owner = @coloc.users.find_by(id: params[:owner_id])
          raise Lending::Error, "Cette personne ne fait pas partie de la coloc" unless owner

          item.owner = owner
        end

        def assign_folder(item)
          raise Lending::Error, "Ce dossier est introuvable" if params[:folder_id].blank?

          folder = LendingFolder.visible_to(@coloc).find_by(id: params[:folder_id])
          raise Lending::Error, "Ce dossier est introuvable" unless folder

          item.folder = folder
        end

        def forbid
          render json: { error: "Accès refusé" }, status: :forbidden
        end
    end
  end
end
