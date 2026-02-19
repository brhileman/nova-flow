Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Authentication
  get "login", to: "sessions#new", as: :login
  get "/auth/google_oauth2/callback", to: "sessions#create"
  get "/auth/failure", to: "sessions#failure"
  delete "logout", to: "sessions#destroy", as: :logout

  # Nova Flow UI routes
  root "home#index"

  # Projects - show for project-specific home, select for switching
  resources :projects, only: [ :new, :create, :show ] do
    member do
      post :select
      get :context      # Show context editor
      post :context     # Save context
    end

    # Project team members
    resources :memberships, controller: "project_memberships", only: [ :create, :destroy ] do
      collection do
        post :join
      end
    end

    # Request groups for organizing requests (kanban sections)
    resources :request_groups, only: [ :create, :destroy, :update ] do
      collection do
        patch :reorder    # Bulk update section positions for drag-and-drop
      end
    end

    # Decomposition plans for breaking down initiatives into requests
    resources :decomposition_plans, only: [ :new, :create, :show ] do
      collection do
        get :new_plan  # Shows the actual new plan form
      end
      member do
        post :followup
        get :poll
        post :approve
        post :cancel
      end
    end
  end

  # Ephemeral intake endpoints (no Request record created yet)
  scope :intake, controller: "intake" do
    post :start, as: :intake_start       # Creates ephemeral agent, returns agent_id
    post :message, as: :intake_message   # Sends message to ephemeral agent
    get :poll, as: :intake_poll          # Checks agent status, extracts plan when ready
  end

  # GitHub webhook receiver
  post "webhooks/github", to: "webhooks#github"

  # ========================================
  # Nova Asana Intake Tool (sub-application)
  # ========================================
  namespace :asana_intake, path: "asana-intake" do
    root "home#index"

    resources :projects, only: [ :show, :new, :create ] do
      member do
        post :select
        get :asana_settings
        post :asana_settings, action: :update_asana_settings
        get :context
        post :context, action: :save_context
      end
      resources :memberships, controller: "memberships", only: [ :create, :destroy ]
    end

    scope :intake, controller: "intake" do
      post :start, as: :intake_start
      post :message, as: :intake_message
      get :poll, as: :intake_poll
    end

    resources :requests, only: [ :index, :show, :new, :create ] do
      member do
        post :comment           # Send followup message to planning agent
        get :poll               # Poll agent status, return Turbo Stream
        patch :update_plan      # Auto-save plan content
        post :send_to_asana     # Push shaped task to Asana on demand
      end
    end
  end

  # ========================================
  # Nova Flow (main application)
  # ========================================
  resources :requests, only: [ :index, :show, :new, :create, :destroy ] do
    collection do
      patch :reorder    # Bulk update positions for drag-and-drop
    end

    member do
      get :poll                  # Polling endpoint - checks agent status, returns Turbo Stream
      post :comment              # Send message to agent (calls agent.followup)
      post :build                # Start execution - launches execution agent
      patch :update_plan         # Auto-save plan content
      post :team_comment         # Add team comment (internal discussion)
      patch :update_group        # Update request's group assignment
      patch :move                # Move request to different kanban section (group + position)
      patch :update_priority     # Update request's priority
      patch :update_assignee     # Update request's assignee
      patch :update_dependencies # Update request's dependencies
      post :fix_ci               # Send CI failure details to agent
    end

    # Nested singular resources for guidance (one per request)
    resource :design_guidance, only: [ :create, :update ] do
      patch :autosave       # Auto-save specs and figma links (JSON)
      post :upload_images   # Auto-upload images (multipart)
    end
    resource :technical_guidance, only: [] do
      post :generate
      post :followup
      get :poll
      patch :update_plan
    end
  end
end
