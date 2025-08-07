require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module HealthvaultApi
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # CORS configuration for API access
    config.middleware.insert_before 0, Rack::Cors do
      allow do
        origins '*' # Configure appropriately for production
        resource '*',
          headers: :any,
          methods: [:get, :post, :put, :patch, :delete, :options, :head],
          expose: ['Authorization', 'Content-Type', 'Accept', 'X-User-Email', 'X-Auth-Token']
      end
    end

    # Configure generators for API-only application
    config.generators do |g|
      g.test_framework :rspec,
        fixtures: false,
        view_specs: false,
        helper_specs: false,
        routing_specs: false
      g.factory_bot dir: 'spec/factories'
      g.skip_routes true
      g.api_only = true
    end

    # Time zone configuration for healthcare data
    config.time_zone = 'UTC' # Use UTC for consistent healthcare data storage

    # Active Job queue adapter
    config.active_job.queue_adapter = :sidekiq

    # Cache store configuration
    config.cache_store = :redis_cache_store, {
      url: ENV.fetch('REDIS_URL', 'redis://localhost:6379/0'),
      namespace: 'healthvault',
      expires_in: 1.hour,
      race_condition_ttl: 5.minutes
    }

    # Session store (for API tokens if needed)
    config.session_store :cache_store, key: '_healthvault_session'

    # Configure Active Storage for document attachments
    config.active_storage.variant_processor = :mini_magick

    # Health check configuration
    config.health_check = {
      uri: 'health_check',
      success: 'success',
      failure: 'failure',
      include_git_revision: false
    }

    # FHIR configuration
    config.fhir = {
      base_url: ENV.fetch('FHIR_BASE_URL', 'http://localhost:3000/fhir'),
      version: '4.0.1'
    }

    # HIPAA compliance settings
    config.hipaa = {
      audit_enabled: true,
      encryption_enabled: true,
      data_retention_days: 365 * 6 # 6 years as per HIPAA requirements
    }

    # Custom autoload paths
    config.autoload_paths += %W[
      #{config.root}/app/services
      #{config.root}/app/policies
      #{config.root}/lib
    ]

    # Eager load paths
    config.eager_load_paths += %W[
      #{config.root}/app/services
      #{config.root}/app/policies
    ]

    # Exception handling for API
    config.exceptions_app = ->(env) {
      ApplicationController.action(:handle_routing_error).call(env)
    }

    # Configure permitted parameters for Devise (if using Devise in future)
    # config.filter_parameters += [:passw, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn]

    # Console configuration
    console do
      ActiveRecord::Base.connection
    end
  end
end