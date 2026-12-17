Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    resources :users, only: [ :create ]
    resource :session, only: [ :show, :create, :destroy ]
    resource :password, only: [ :create, :update ]
    resource :push_subscription, only: [ :show, :update, :destroy ] do
      post :trial
    end
    resources :colocs, only: [ :index, :show, :create, :update ] do
      resources :memberships, only: [ :destroy ], param: :user_id, module: :colocs do
        member do
          get :departure
        end
      end
      resource :invitation, only: [ :create ], module: :colocs
      resource :calendar, only: [ :show ], module: :colocs
      resources :events, only: [ :create, :update, :destroy ], module: :colocs do
        resource :reminder, only: [ :create, :destroy ]
      end
      resources :tasks, only: [ :create, :update, :destroy ], module: :colocs do
        collection do
          get :inbox
        end
        resource :completion, only: [ :create, :destroy ]
        resource :mute, only: [ :create, :destroy ]
      end
      resources :rotations, only: [ :create, :update, :destroy ], module: :colocs
      resources :profiles, only: [ :show, :update ], module: :colocs
      resource :lending, only: [ :show ], module: :colocs
      resources :lending_folders, only: [ :create, :update, :destroy ], module: :colocs
      resources :lending_items, only: [ :create, :update, :destroy ], module: :colocs
      resources :borrow_requests, only: [ :create, :update ], module: :colocs
    end
    get "invitations/:token", to: "invitations#show", as: :invitation
    post "invitations/:token", to: "invitations#create"
  end
end
