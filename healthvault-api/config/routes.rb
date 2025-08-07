Rails.application.routes.draw do
  # Health check endpoint
  health_check_routes

  # API versioning
  namespace :api do
    namespace :v1 do
      # Authentication routes
      post '/auth/login', to: 'authentication#login'
      post '/auth/logout', to: 'authentication#logout'
      post '/auth/refresh', to: 'authentication#refresh'

      # Patient management routes
      resources :patients do
        # FHIR-compliant patient endpoint
        get :fhir, on: :member
        
        # Patient-related resources
        resources :encounters, only: [:index, :show, :create, :update]
        resources :observations, only: [:index, :show, :create, :update]
        resources :medications, only: [:index, :show, :create, :update]
        resources :appointments, only: [:index, :show, :create, :update, :destroy]
        
        # Patient documents and attachments
        resources :documents, only: [:index, :show, :create, :destroy]
      end

      # Provider management routes
      resources :providers do
        # Provider availability and scheduling
        resources :schedules, only: [:index, :show, :create, :update, :destroy]
        resources :appointments, only: [:index, :show]
      end

      # Encounter management routes
      resources :encounters do
        # SOAP notes and clinical documentation
        resources :soap_notes, only: [:show, :create, :update]
        resources :observations, only: [:index, :create]
        resources :medications, only: [:index, :create]
      end

      # Observation management routes (lab results, vitals)
      resources :observations do
        # FHIR-compliant observation endpoint
        get :fhir, on: :member
      end

      # Medication management routes
      resources :medications do
        # Medication history and interactions
        get :history, on: :member
        get :interactions, on: :member
      end

      # Appointment management routes
      resources :appointments do
        # Appointment status updates
        patch :confirm, on: :member
        patch :cancel, on: :member
        patch :complete, on: :member
        patch :reschedule, on: :member
      end

      # FHIR-compliant endpoints
      scope :fhir, defaults: { format: :json } do
        # Patient resource endpoints
        get '/Patient', to: 'fhir/patients#index'
        get '/Patient/:id', to: 'fhir/patients#show'
        post '/Patient', to: 'fhir/patients#create'
        put '/Patient/:id', to: 'fhir/patients#update'

        # Observation resource endpoints
        get '/Observation', to: 'fhir/observations#index'
        get '/Observation/:id', to: 'fhir/observations#show'
        post '/Observation', to: 'fhir/observations#create'
        put '/Observation/:id', to: 'fhir/observations#update'

        # Encounter resource endpoints
        get '/Encounter', to: 'fhir/encounters#index'
        get '/Encounter/:id', to: 'fhir/encounters#show'
        post '/Encounter', to: 'fhir/encounters#create'
        put '/Encounter/:id', to: 'fhir/encounters#update'

        # Medication resource endpoints
        get '/Medication', to: 'fhir/medications#index'
        get '/Medication/:id', to: 'fhir/medications#show'

        # Appointment resource endpoints
        get '/Appointment', to: 'fhir/appointments#index'
        get '/Appointment/:id', to: 'fhir/appointments#show'
        post '/Appointment', to: 'fhir/appointments#create'
        put '/Appointment/:id', to: 'fhir/appointments#update'
      end

      # Administrative routes
      namespace :admin do
        resources :audit_logs, only: [:index, :show]
        resources :system_metrics, only: [:index]
        resources :user_management, only: [:index, :show, :create, :update, :destroy]
      end

      # Clinical decision support
      namespace :clinical do
        post '/decision_support', to: 'decision_support#evaluate'
        get '/drug_interactions', to: 'decision_support#drug_interactions'
        get '/allergy_alerts', to: 'decision_support#allergy_alerts'
        get '/lab_alerts', to: 'decision_support#lab_alerts'
      end

      # Reporting and analytics
      namespace :reports do
        get '/patient_summary/:patient_id', to: 'patient_reports#summary'
        get '/encounter_summary/:encounter_id', to: 'encounter_reports#summary'
        get '/provider_productivity/:provider_id', to: 'provider_reports#productivity'
        get '/system_usage', to: 'system_reports#usage'
      end
    end
  end

  # Catch-all route for undefined endpoints
  match '*unmatched_route', to: 'application#handle_routing_error', via: :all

  # Root route for API information
  root 'home#index'
end