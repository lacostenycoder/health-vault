# frozen_string_literal: true

# == Schema Information
#
# Table name: audit_logs
#
#  id             :bigint           not null, primary key
#  auditable_type :string           not null
#  auditable_id   :bigint           not null
#  user_id        :bigint
#  action         :string           not null
#  details        :jsonb            default({})
#  ip_address     :string
#  user_agent     :string
#  session_id     :string
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#
# Indexes
#
#  index_audit_logs_on_action                            (action)
#  index_audit_logs_on_auditable_type_and_auditable_id  (auditable_type,auditable_id)
#  index_audit_logs_on_created_at                       (created_at)
#  index_audit_logs_on_details                          (details) USING gin
#  index_audit_logs_on_user_id                          (user_id)
#
# Foreign Keys
#
#  fk_rails_... (user_id => providers.id)
#

class AuditLog < ApplicationRecord
  # Associations
  belongs_to :auditable, polymorphic: true
  belongs_to :user, class_name: 'Provider', optional: true

  # Validations
  validates :action, presence: true
  validates :details, presence: true

  # Scopes
  scope :by_user, ->(user_id) { where(user_id: user_id) }
  scope :by_action, ->(action) { where(action: action) }
  scope :by_auditable, ->(type, id) { where(auditable_type: type, auditable_id: id) }
  scope :recent, ->(days = 30) { where('created_at >= ?', days.days.ago) }
  scope :today, -> { where(created_at: Date.current.beginning_of_day..Date.current.end_of_day) }

  # Class methods
  def self.log_hipaa_access(resource, user, action = 'access')
    create!(
      auditable: resource,
      user: user,
      action: action,
      details: {
        hipaa_access: true,
        resource_type: resource.class.name,
        timestamp: Time.current
      },
      ip_address: Current.ip_address,
      user_agent: Current.user_agent,
      session_id: Current.session_id
    )
  end

  # Instance methods
  def formatted_details
    return 'No details' if details.blank?
    
    details.map do |key, value|
      "#{key.humanize}: #{format_detail_value(value)}"
    end.join(', ')
  end

  def action_description
    case action
    when 'create'
      "Created #{auditable_type.humanize.downcase}"
    when 'update'
      "Updated #{auditable_type.humanize.downcase}"
    when 'destroy'
      "Deleted #{auditable_type.humanize.downcase}"
    when 'access'
      "Accessed #{auditable_type.humanize.downcase}"
    else
      action.humanize
    end
  end

  def user_name
    user&.full_name || 'System'
  end

  def occurred_at
    created_at
  end

  def is_hipaa_relevant?
    auditable_type.in?(%w[Patient Encounter Observation Medication]) ||
      details['hipaa_access'] == true
  end

  def sensitive_data_accessed?
    return false unless details.present?
    
    sensitive_fields = %w[ssn medical_record_number diagnosis assessment plan]
    changed_attributes = details['changed_attributes'] || []
    
    sensitive_fields.any? { |field| changed_attributes.include?(field) }
  end

  private

  def format_detail_value(value)
    case value
    when Hash
      value.map { |k, v| "#{k}: #{v}" }.join(', ')
    when Array
      value.join(', ')
    when Time, DateTime
      value.strftime('%B %d, %Y at %I:%M %p')
    else
      value.to_s
    end
  end
end