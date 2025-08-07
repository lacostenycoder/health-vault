# frozen_string_literal: true

module AuthenticationHelper
  def authenticate_as(user)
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

  def authenticate_request_as(user)
    headers = authenticate_as(user)
    headers.each { |key, value| request.headers[key] = value }
  end
end