module Api
  module Colocs
    class LendingFoldersController < ApplicationController
      include ColocScoped
      include LendingCatalog

      def create
        folder = @coloc.lending_folders.new(
          name: params[:name].to_s,
          created_by: Current.user,
          parent: parent_folder
        )
        save_folder(folder, :created)
      rescue Lending::Error => error
        render json: { errors: [ error.message ] }, status: :unprocessable_entity
      end

      def update
        folder = visible_folder
        if folder.system?
          return render json: { errors: [ "Ce dossier ne peut pas être modifié" ] }, status: :unprocessable_entity
        end
        return forbid unless manageable_custom?(folder)

        folder.name = params[:name].to_s
        save_folder(folder, :ok)
      end

      def destroy
        folder = visible_folder
        return forbid if !folder.system? && !manageable_custom?(folder)
        if folder.filled_for?(@coloc) && !purge?
          return render json: { errors: [ "Ce dossier n'est pas vide" ] }, status: :unprocessable_entity
        end

        if folder.system?
          folder.hide_from!(@coloc, purge: purge?)
        else
          purge? ? folder.destroy_with_contents! : folder.destroy!
        end
        head :no_content
      end

      private
        def save_folder(folder, status)
          if folder.save
            render json: { folder: folder.api_json }, status:
          else
            render json: { errors: folder.errors.full_messages }, status: :unprocessable_entity
          end
        rescue ActiveRecord::RecordNotUnique
          render json: { errors: [ "Le nom est déjà utilisé" ] }, status: :unprocessable_entity
        end

        def visible_folder
          LendingFolder.visible_to(@coloc).find(params[:id])
        end

        def parent_folder
          return if params[:parent_id].blank?

          parent = LendingFolder.visible_to(@coloc).find_by(id: params[:parent_id])
          raise Lending::Error, "Ce dossier est introuvable" unless parent

          parent
        end

        def purge?
          ActiveModel::Type::Boolean.new.cast(params[:purge])
        end

        def manageable_custom?(folder)
          folder.created_by_id == Current.user.id || !@coloc.memberships.exists?(user_id: folder.created_by_id)
        end

        def forbid
          render json: { error: "Accès refusé" }, status: :forbidden
        end
    end
  end
end
