# frozen_string_literal: true

module RequestSpecHelper
  def api_headers
    {
      'Content-Type' => 'application/json',
      'Accept' => 'application/json'
    }
  end

  def authenticated_headers(user)
    api_headers.merge(authenticate_as(user))
  end

  def make_request(method, path, params = {}, headers = {})
    case method.to_sym
    when :get
      get path, params: params, headers: headers
    when :post
      post path, params: params.to_json, headers: headers
    when :put
      put path, params: params.to_json, headers: headers
    when :patch
      patch path, params: params.to_json, headers: headers
    when :delete
      delete path, headers: headers
    end
  end

  def make_authenticated_request(method, path, user, params = {})
    make_request(method, path, params, authenticated_headers(user))
  end

  # Helpers for common request patterns
  def get_with_auth(path, user, params = {})
    get path, params: params, headers: authenticated_headers(user)
  end

  def post_with_auth(path, user, params = {})
    post path, params: params.to_json, headers: authenticated_headers(user)
  end

  def put_with_auth(path, user, params = {})
    put path, params: params.to_json, headers: authenticated_headers(user)
  end

  def patch_with_auth(path, user, params = {})
    patch path, params: params.to_json, headers: authenticated_headers(user)
  end

  def delete_with_auth(path, user)
    delete path, headers: authenticated_headers(user)
  end

  # FHIR-specific helpers
  def get_fhir_resource(resource_type, id, user)
    get_with_auth("/api/v1/fhir/#{resource_type}/#{id}", user)
  end

  def get_fhir_collection(resource_type, user, params = {})
    get_with_auth("/api/v1/fhir/#{resource_type}", user, params)
  end

  # Test data helpers
  def patient_params(overrides = {})
    {
      patient: {
        first_name: 'John',
        last_name: 'Doe',
        date_of_birth: '1990-01-01',
        gender: 'male',
        phone_primary: '555-123-4567',
        email: 'john.doe@example.com'
      }.merge(overrides)
    }
  end

  def provider_params(overrides = {})
    {
      provider: {
        first_name: 'Jane',
        last_name: 'Smith',
        email: 'jane.smith@hospital.com',
        role: 'physician',
        department: 'internal_medicine',
        hire_date: '2020-01-01'
      }.merge(overrides)
    }
  end

  def appointment_params(patient_id, provider_id, overrides = {})
    {
      appointment: {
        patient_id: patient_id,
        provider_id: provider_id,
        appointment_type: 'consultation',
        scheduled_at: 1.week.from_now.iso8601,
        duration_minutes: 30,
        location: 'Room 101',
        reason: 'Annual checkup'
      }.merge(overrides)
    }
  end

  def observation_params(patient_id, provider_id, overrides = {})
    {
      observation: {
        patient_id: patient_id,
        provider_id: provider_id,
        observation_type: 'vital_signs',
        category: 'vital_signs',
        code: '8480-6',
        code_system: 'LOINC',
        display_name: 'Systolic blood pressure',
        value_type: 'quantity',
        value_quantity: 120.0,
        unit: 'mmHg',
        status: 'final',
        effective_datetime: Time.current.iso8601
      }.merge(overrides)
    }
  end

  # Assertion helpers
  def expect_unauthorized
    expect(response).to have_http_status(:unauthorized)
    expect(json_response[:success]).to be false
  end

  def expect_forbidden
    expect(response).to have_http_status(:forbidden)
    expect(json_response[:success]).to be false
  end

  def expect_not_found
    expect(response).to have_http_status(:not_found)
    expect(json_response[:success]).to be false
  end

  def expect_validation_error(field = nil)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(json_response[:success]).to be false
    expect(json_response).to have_key(:errors)
    
    if field
      expect(json_response[:errors].join(' ')).to include(field.to_s)
    end
  end

  def expect_created_resource(resource_attributes = {})
    expect(response).to have_http_status(:created)
    expect(json_response[:success]).to be true
    expect(json_response).to have_key(:data)
    
    resource_attributes.each do |key, value|
      expect(json_response[:data][key]).to eq(value)
    end
  end

  # HIPAA audit helpers
  def expect_audit_log_created_for(resource, action = 'create')
    expect(AuditLog.where(
      auditable: resource,
      action: action.to_s
    )).to exist
  end

  def expect_patient_access_logged(patient, user)
    expect(AuditLog.where(
      auditable: patient,
      user: user,
      action: 'patient_access'
    )).to exist
  end
end