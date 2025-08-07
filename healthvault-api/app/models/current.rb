# frozen_string_literal: true

# Thread-safe current context for request-scoped data
# Used for tracking current user, IP address, etc. for audit logging
class Current < ActiveSupport::CurrentAttributes
  attribute :user, :ip_address, :user_agent, :session_id, :request_id

  def user=(user)
    super
    Time.zone = user&.time_zone
  end

  def user_id
    user&.id
  end

  def authenticated?
    user.present?
  end

  def admin?
    user&.role == 'administrator'
  end

  def provider?
    user.present?
  end
end