# frozen_string_literal: true

module Auditable
  extend ActiveSupport::Concern

  included do
    has_many :audit_logs, as: :auditable, dependent: :destroy
    
    after_create :log_create_action
    after_update :log_update_action, if: :saved_changes?
    after_destroy :log_destroy_action
  end

  private

  def log_create_action
    create_audit_entry('create', {
      created_attributes: attributes.except('created_at', 'updated_at')
    })
  end

  def log_update_action
    changes_data = saved_changes.except('updated_at', 'created_at')
    return if changes_data.empty?

    create_audit_entry('update', {
      changed_attributes: changes_data
    })
  end

  def log_destroy_action
    create_audit_entry('destroy', {
      destroyed_attributes: attributes
    })
  end

  def create_audit_entry(action, details = {})
    audit_logs.create!(
      action: action,
      user: Current.user,
      details: details.merge({
        timestamp: Time.current,
        ip_address: Current.ip_address,
        user_agent: Current.user_agent,
        session_id: Current.session_id
      })
    )
  rescue StandardError => e
    Rails.logger.error "Failed to create audit log: #{e.message}"
    # Don't raise the error to avoid breaking the main operation
  end
end