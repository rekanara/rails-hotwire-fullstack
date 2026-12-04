Rails.application.routes.draw do
  # Load balancer / kamal-proxy health check: 200 when the app boots.
  get "up" => "rails/health#show", as: :rails_health_check

  root "dashboard#show"

  # Sign-in (session cookie), 2FA challenge, password reset, invitations,
  # email verification. Public unless noted.
  resource :session, only: %i[new create destroy]
  resource :two_factor_challenge, path: "session/two-factor", only: %i[show create]
  resources :passwords, param: :token, only: %i[new create edit update]
  resources :invitations, param: :token, only: %i[show update]
  resources :email_verifications, param: :token, only: %i[show update create]
  resource :locale, only: :update

  # Self-service for the signed-in user.
  namespace :account do
    resource :profile, only: %i[show update] do
      delete :avatar, action: :destroy_avatar
    end
    resource :password, only: :update
    resource :two_factor, only: %i[show create update destroy] do
      post :backup_codes
    end
    resources :sessions, only: %i[index destroy] do
      delete :others, on: :collection, action: :destroy_others
    end
    resources :devices, only: :destroy
  end

  resources :notifications, only: :index do
    post :read, on: :member
    post :read_all, on: :collection
  end
  resources :announcements, only: %i[index show]

  # Administration; each controller names the permission it needs.
  namespace :admin do
    resources :users do
      collection do
        get :export
        get :import_template
        get :import, action: :new_import
        post :import, action: :preview_import
        post :import_confirm, action: :create_import
        post :bulk
      end
      member do
        post :invite
        post :restore
      end
    end
    resources :roles do
      resource :permissions, only: :update, controller: :role_permissions
    end
    resources :permissions, only: :index
    resources :audit_logs, only: :index
    resource :settings, only: %i[show update]
    resources :announcements, except: :show
    resources :api_keys, only: %i[index new create edit update destroy]
    resources :webhook_events, only: :index do
      post :replay, on: :member
    end
    resource :system, only: :show, controller: :system do
      post :cleanup
    end
    mount MissionControl::Jobs::Engine, at: "/jobs"
  end

  # Payment provider callbacks (server to server, verified by signature).
  post "webhooks/midtrans" => "webhooks#midtrans"

  # JSON API for mobile clients, isolated in config/routes/api.rb.
  draw :api
end
