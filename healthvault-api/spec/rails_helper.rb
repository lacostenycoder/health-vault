# frozen_string_literal: true

# This file is copied to spec/ when you run 'rails generate rspec:install'
require 'spec_helper'
ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
# Prevent database truncation if the environment is production
abort("The Rails environment is running in production mode!") if Rails.env.production?

require 'rspec/rails'
require 'factory_bot_rails'
require 'faker'
require 'shoulda/matchers'
require 'database_cleaner/active_record'
require 'webmock/rspec'
require 'vcr'
require 'timecop'

# Add additional requires below this line. Rails is not loaded until this point!

# Requires supporting ruby files with custom matchers and macros, etc, in
# spec/support/ and its subdirectories. Files matching `spec/**/*_spec.rb` are
# run as spec files by default. This behavior can be changed by removing the line
# below or adding different patterns to it.
Dir[Rails.root.join('spec', 'support', '**', '*.rb')].sort.each { |f| require f }

# Checks for pending migrations and applies them before tests are run.
# If you are not using ActiveRecord, you can remove these lines.
begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  puts e.to_s.strip
  exit 1
end

RSpec.configure do |config|
  # Remove this line if you're not using ActiveRecord or ActiveRecord fixtures
  config.fixture_paths = ["#{::Rails.root}/spec/fixtures"]

  # If you're not using ActiveRecord, or you'd prefer not to run each of your
  # examples within a transaction, remove the following line or assign false
  # instead of true.
  config.use_transactional_fixtures = true

  # You can uncomment this line to turn off ActiveRecord support entirely.
  # config.use_active_record = false

  # RSpec Rails can automatically mix in different behaviours to your tests
  # based on their file location, for example enabling you to call `get` and
  # `post` in specs under `spec/controllers`.
  #
  # You can disable this behaviour by removing the line below, and instead
  # explicitly tag your specs with their type, e.g.:
  #
  #     RSpec.describe UsersController, type: :controller do
  #       # ...
  #     end
  #
  # The different available types are documented in the features, such as in
  # https://relishapp.com/rspec/rspec-rails/docs
  config.infer_spec_type_from_file_location!

  # Filter lines from Rails gems in backtraces.
  config.filter_rails_from_backtrace!
  # arbitrary gems may also be filtered via:
  # config.filter_gems_from_backtrace("gem name")

  # Include FactoryBot methods
  config.include FactoryBot::Syntax::Methods

  # Include custom helpers
  config.include RequestSpecHelper, type: :request
  config.include AuthenticationHelper, type: :request
  config.include JsonHelper, type: :request

  # Database Cleaner configuration
  config.before(:suite) do
    DatabaseCleaner.clean_with(:truncation)
    DatabaseCleaner.strategy = :transaction
  end

  config.around(:each) do |example|
    DatabaseCleaner.cleaning do
      example.run
    end
  end

  # Shoulda Matchers configuration
  Shoulda::Matchers.configure do |shoulda_config|
    shoulda_config.integrate do |with|
      with.test_framework :rspec
      with.library :rails
    end
  end

  # VCR configuration for external API mocking
  VCR.configure do |vcr_config|
    vcr_config.cassette_library_dir = 'spec/vcr_cassettes'
    vcr_config.hook_into :webmock
    vcr_config.configure_rspec_metadata!
    vcr_config.ignore_localhost = true
    vcr_config.default_cassette_options = { record: :once }
    
    # Filter sensitive data
    vcr_config.filter_sensitive_data('<JWT_SECRET>') { Rails.application.secret_key_base }
  end

  # WebMock configuration
  WebMock.disable_net_connect!(allow_localhost: true)

  # Current context setup for tests
  config.before(:each) do
    Current.user = nil
    Current.ip_address = '127.0.0.1'
    Current.user_agent = 'Test Agent'
    Current.session_id = 'test_session'
    Current.request_id = SecureRandom.uuid
  end

  # Time travel cleanup
  config.after(:each) do
    Timecop.return
  end

  # Custom matchers and helpers
  config.include(Module.new do
    # Helper to create authenticated requests
    def auth_headers_for(user)
      token_payload = {
        provider_id: user.id,
        email: user.email,
        role: user.role,
        issued_at: Time.current.to_i,
        expires_at: 24.hours.from_now.to_i
      }
      
      token = JWT.encode(token_payload, Rails.application.secret_key_base, 'HS256')
      { 'Authorization' => "Bearer #{token}" }
    end

    # Helper to parse JSON responses
    def json_response
      JSON.parse(response.body, symbolize_names: true)
    end

    # Helper to expect successful API responses
    def expect_successful_response(expected_message = nil)
      expect(response).to have_http_status(:success)
      expect(json_response[:success]).to be true
      expect(json_response[:message]).to eq(expected_message) if expected_message
    end

    # Helper to expect error responses
    def expect_error_response(status, expected_message = nil)
      expect(response).to have_http_status(status)
      expect(json_response[:success]).to be false
      expect(json_response[:message]).to eq(expected_message) if expected_message
    end

    # Helper to expect FHIR bundle responses
    def expect_fhir_bundle(resource_type, expected_count = nil)
      expect(response).to have_http_status(:ok)
      expect(json_response[:resourceType]).to eq('Bundle')
      expect(json_response[:entry]).to be_an(Array)
      
      if expected_count
        expect(json_response[:entry].count).to eq(expected_count)
        expect(json_response[:total]).to eq(expected_count)
      end
      
      json_response[:entry].each do |entry|
        expect(entry[:resource][:resourceType]).to eq(resource_type)
      end
    end

    # Helper to create test patients with different characteristics
    def create_test_patients
      {
        adult_male: create(:patient, gender: 'male', date_of_birth: 30.years.ago.to_date),
        adult_female: create(:patient, gender: 'female', date_of_birth: 25.years.ago.to_date),
        elderly: create(:patient, date_of_birth: 75.years.ago.to_date),
        pediatric: create(:patient, date_of_birth: 8.years.ago.to_date),
        with_allergies: create(:patient, allergies: 'penicillin, shellfish'),
        with_provider: create(:patient, :with_preferred_provider)
      }
    end

    # Helper for HIPAA compliance testing
    def expect_audit_log_created(auditable, action)
      expect(AuditLog.where(
        auditable: auditable,
        action: action.to_s
      )).to exist
    end

    # Helper to mock clinical decision service
    def mock_clinical_decision_service(alerts = [])
      allow_any_instance_of(ClinicalDecisionService)
        .to receive(:evaluate_all_rules)
        .and_return(alerts)
    end

    # Helper to create critical lab values
    def create_critical_observation(patient, provider, code, value)
      create(:observation, :critical,
        patient: patient,
        provider: provider,
        code: code,
        value_quantity: value
      )
    end
  end)

  # Performance testing helpers
  config.around(:each, :performance) do |example|
    start_time = Time.current
    example.run
    end_time = Time.current
    
    puts "Test completed in #{(end_time - start_time).round(3)}s" if example.metadata[:verbose]
  end

  # FHIR testing helpers
  config.include(Module.new do
    def validate_fhir_patient(fhir_resource, patient)
      expect(fhir_resource[:resourceType]).to eq('Patient')
      expect(fhir_resource[:active]).to eq(patient.active?)
      expect(fhir_resource[:birthDate]).to eq(patient.date_of_birth.iso8601)
      expect(fhir_resource[:gender]).to eq(patient.gender)
      
      # Validate name
      name = fhir_resource[:name].first
      expect(name[:family]).to eq(patient.last_name)
      expect(name[:given]).to include(patient.first_name)
    end

    def validate_fhir_observation(fhir_resource, observation)
      expect(fhir_resource[:resourceType]).to eq('Observation')
      expect(fhir_resource[:status]).to match(/final|preliminary|amended/)
      expect(fhir_resource[:effectiveDateTime]).to be_present
      expect(fhir_resource[:code][:coding]).to be_an(Array)
    end
  end)
end