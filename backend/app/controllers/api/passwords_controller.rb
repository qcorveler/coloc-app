module Api
  class PasswordsController < ApplicationController
    skip_before_action :require_authentication

    def create
      render json: { message: Passwords::RequestReset.call(params[:email]) }
    end

    def update
      user = User.find_by_token_for(:password_reset, params[:token].to_s)
      unless user
        return render json: { errors: [ "Ce lien n'est plus valable." ] }, status: :unprocessable_entity
      end

      if user.reset_password(params[:password], params[:password_confirmation])
        head :no_content
      else
        render json: { errors: user.errors.full_messages }, status: :unprocessable_entity
      end
    end
  end
end
