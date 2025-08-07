# frozen_string_literal: true

class ApplicationController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods
  
  # Error handling
  rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
  rescue_from ActiveRecord::RecordInvalid, with: :render_unprocessable_entity
  rescue_from ActionController::ParameterMissing, with: :render_bad_request
  rescue_from StandardError, with: :render_internal_server_error

  # Authentication
  before_action :authenticate_request, except: [:handle_routing_error]
  before_action :set_current_context

  # HIPAA compliance logging
  after_action :log_request_for_audit

  def handle_routing_error
    render_error(
      'Endpoint not found',
      status: :not_found
    )
  end

  private

  def authenticate_request
    token = request.headers['Authorization']&.split(' ')&.last
    return render_unauthorized unless token

    begin
      decoded_token = JWT.decode(token, Rails.application.secret_key_base, true, algorithm: 'HS256')
      provider_id = decoded_token.first['provider_id']
      @current_provider = Provider.find(provider_id)
      Current.user = @current_provider
    rescue JWT::DecodeError, ActiveRecord::RecordNotFound
      render_unauthorized
    end
  end

  def set_current_context
    Current.ip_address = request.remote_ip
    Current.user_agent = request.user_agent
    Current.session_id = session.id if session
    Current.request_id = request.uuid
  end

  def log_request_for_audit
    return unless @current_provider && should_audit_request?

    AuditLog.create!(
      auditable: @current_provider,
      user: @current_provider,
      action: 'api_request',
      details: {
        method: request.method,
        path: request.path,
        params: filtered_params.to_h,
        status: response.status,
        timestamp: Time.current
      },
      ip_address: Current.ip_address,
      user_agent: Current.user_agent,
      session_id: Current.session_id
    )
  rescue StandardError => e
    Rails.logger.error "Failed to log audit entry: #{e.message}"
  end

  def should_audit_request?
    # Log all patient data access and modifications
    sensitive_controllers = %w[patients encounters observations medications appointments]
    controller_name.in?(sensitive_controllers) || 
      request.path.include?('/fhir/') ||
      !request.get?
  end

  def filtered_params
    params.except(:controller, :action, :format, :authenticity_token)
  end

  # Pagination helpers
  def pagination_meta(collection)
    {
      current_page: collection.current_page,
      next_page: collection.next_page,
      prev_page: collection.prev_page,
      total_pages: collection.total_pages,
      total_count: collection.total_count
    }
  end

  def paginate_collection(collection, per_page: 25)
    page = params[:page] || 1
    per_page = [params[:per_page]&.to_i || per_page, 100].min # Max 100 per page
    collection.page(page).per(per_page)
  end

  # Response helpers
  def render_success(data = nil, message: 'Success', status: :ok, meta: {})
    response_body = {
      success: true,
      message: message,
      meta: meta
    }
    response_body[:data] = data if data
    render json: response_body, status: status
  end

  def render_error(message, status: :bad_request, errors: nil)
    response_body = {
      success: false,
      message: message
    }
    response_body[:errors] = errors if errors
    render json: response_body, status: status
  end

  # Error handlers
  def render_not_found(exception = nil)
    render_error(
      exception&.message || 'Record not found',
      status: :not_found
    )
  end

  def render_unauthorized
    render_error(
      'Unauthorized access',
      status: :unauthorized
    )
  end

  def render_forbidden
    render_error(
      'Access forbidden',
      status: :forbidden
    )
  end

  def render_unprocessable_entity(exception)
    render_error(
      'Validation failed',
      status: :unprocessable_entity,
      errors: exception.record.errors.full_messages
    )
  end

  def render_bad_request(exception)
    render_error(
      exception.message,
      status: :bad_request
    )
  end

  def render_internal_server_error(exception)
    Rails.logger.error "Internal Server Error: #{exception.message}"
    Rails.logger.error exception.backtrace.join("\n")

    render_error(
      'Internal server error',
      status: :internal_server_error
    )
  end

  # Authorization helpers
  def authorize_patient_access(patient)
    unless @current_provider.can_see_patient?(patient)
      raise ActiveRecord::RecordNotFound, 'Patient not found or access denied'
    end
    
    # Log HIPAA-relevant access
    AuditLog.log_hipaa_access(patient, @current_provider, 'access')
  end

  def authorize_resource_access(resource)
    case resource
    when Patient
      authorize_patient_access(resource)
    when Encounter, Observation, Medication, Appointment
      authorize_patient_access(resource.patient)
    else
      # Log general resource access
      AuditLog.log_hipaa_access(resource, @current_provider, 'access')
    end
  end

  # Search and filter helpers
  def build_search_scope(base_scope)
    scope = base_scope

    if params[:search].present?
      scope = scope.search(params[:search])
    end

    if params[:start_date].present? || params[:end_date].present?
      scope = scope.date_range_search(params[:start_date], params[:end_date])
    end

    scope = apply_additional_filters(scope) if respond_to?(:apply_additional_filters, true)
    scope
  end

  def serialize_collection(collection, serializer_class, include_meta: true)
    serialized_data = collection.map do |item|
      serializer_class.new(item).serializable_hash[:data][:attributes]
    end

    response_data = { data: serialized_data }
    
    if include_meta && collection.respond_to?(:current_page)
      response_data[:meta] = pagination_meta(collection)
    end

    response_data
  end

  # FHIR helpers
  def render_fhir_bundle(resources, bundle_type: 'searchset')
    bundle = {
      resourceType: 'Bundle',
      id: SecureRandom.uuid,
      type: bundle_type,
      timestamp: Time.current.iso8601,
      total: resources.count,
      entry: resources.map do |resource|
        {
          fullUrl: "#{request.base_url}/fhir/#{resource.fhir_resource_type}/#{resource.fhir_id || resource.id}",
          resource: resource.to_fhir
        }
      end
    }

    render json: bundle, status: :ok
  end

  def render_fhir_resource(resource)
    authorize_resource_access(resource)
    render json: resource.to_fhir, status: :ok
  end
end