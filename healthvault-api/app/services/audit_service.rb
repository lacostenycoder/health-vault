# frozen_string_literal: true

class AuditService
  attr_reader :user, :resource, :action, :details, :request_info

  def initialize(user: nil, resource: nil, action: nil, details: {}, request_info: {})
    @user = user
    @resource = resource
    @action = action
    @details = details || {}
    @request_info = request_info || {}
  end

  # Main method to create audit log entries
  def log_event
    audit_log = AuditLog.create!(
      auditable: resource,
      user: user,
      action: action.to_s,
      details: build_audit_details,
      ip_address: request_info[:ip_address] || Current.ip_address,
      user_agent: request_info[:user_agent] || Current.user_agent,
      session_id: request_info[:session_id] || Current.session_id
    )

    # Send real-time notifications for critical events
    handle_critical_events(audit_log) if critical_event?

    audit_log
  end

  # Convenience methods for common audit events
  def self.log_patient_access(patient, user, access_type = 'view')
    new(
      user: user,
      resource: patient,
      action: 'patient_access',
      details: {
        access_type: access_type,
        patient_mrn: patient.medical_record_number,
        patient_name: patient.full_name,
        hipaa_relevant: true
      }
    ).log_event
  end

  def self.log_medication_prescribed(medication, prescriber)
    new(
      user: prescriber,
      resource: medication,
      action: 'medication_prescribed',
      details: {
        medication_name: medication.medication_name,
        patient_mrn: medication.patient.medical_record_number,
        controlled_substance: medication.controlled_substance?,
        dea_schedule: medication.dea_schedule,
        hipaa_relevant: true
      }
    ).log_event
  end

  def self.log_critical_value(observation, reviewer)
    new(
      user: reviewer,
      resource: observation,
      action: 'critical_value_review',
      details: {
        test_name: observation.display_name,
        value: observation.display_value,
        patient_mrn: observation.patient.medical_record_number,
        critical: true,
        requires_immediate_attention: true
      }
    ).log_event
  end

  def self.log_login_attempt(provider, success, failure_reason = nil)
    action = success ? 'login_success' : 'login_failure'
    
    new(
      user: provider,
      resource: provider,
      action: action,
      details: {
        success: success,
        failure_reason: failure_reason,
        login_timestamp: Time.current,
        security_event: true
      }
    ).log_event
  end

  def self.log_data_export(user, export_type, record_count, filters = {})
    new(
      user: user,
      resource: user,
      action: 'data_export',
      details: {
        export_type: export_type,
        record_count: record_count,
        filters: filters,
        exported_at: Time.current,
        hipaa_relevant: true,
        data_disclosure: true
      }
    ).log_event
  end

  def self.log_system_access(user, system_component, operation)
    new(
      user: user,
      resource: user,
      action: 'system_access',
      details: {
        component: system_component,
        operation: operation,
        administrative_action: user&.role == 'administrator',
        timestamp: Time.current
      }
    ).log_event
  end

  def self.log_record_modification(record, user, changed_fields, old_values = {})
    new(
      user: user,
      resource: record,
      action: 'record_modification',
      details: {
        changed_fields: changed_fields,
        old_values: old_values,
        record_type: record.class.name,
        hipaa_relevant: hipaa_relevant_record?(record),
        modification_timestamp: Time.current
      }
    ).log_event
  end

  def self.log_unauthorized_access_attempt(resource, user, attempted_action)
    new(
      user: user,
      resource: resource,
      action: 'unauthorized_access_attempt',
      details: {
        attempted_action: attempted_action,
        resource_type: resource.class.name,
        security_violation: true,
        requires_investigation: true,
        timestamp: Time.current
      }
    ).log_event
  end

  # HIPAA compliance reporting methods
  def self.generate_hipaa_audit_report(start_date, end_date, options = {})
    base_scope = AuditLog.where(created_at: start_date..end_date)
    
    # Filter for HIPAA-relevant activities
    hipaa_activities = base_scope.where(
      "details->>'hipaa_relevant' = 'true' OR details->>'patient_access' = 'true'"
    )

    report_data = {
      report_period: {
        start_date: start_date,
        end_date: end_date
      },
      total_audit_entries: hipaa_activities.count,
      patient_access_events: count_by_action(hipaa_activities, 'patient_access'),
      medication_events: count_by_action(hipaa_activities, 'medication_prescribed'),
      critical_value_events: count_by_action(hipaa_activities, 'critical_value_review'),
      unauthorized_attempts: count_by_action(hipaa_activities, 'unauthorized_access_attempt'),
      data_exports: count_by_action(hipaa_activities, 'data_export'),
      user_activity_summary: user_activity_summary(hipaa_activities),
      security_events: security_events_summary(hipaa_activities),
      recommendations: generate_audit_recommendations(hipaa_activities)
    }

    # Include patient-specific access if requested
    if options[:include_patient_access] && options[:patient_id]
      report_data[:patient_specific_access] = patient_access_history(
        options[:patient_id], start_date, end_date
      )
    end

    report_data
  end

  def self.detect_suspicious_activity(lookback_days = 30)
    start_date = lookback_days.days.ago
    recent_logs = AuditLog.where(created_at: start_date..Time.current)

    suspicious_patterns = []

    # Multiple failed login attempts
    failed_logins = recent_logs.where(action: 'login_failure')
                              .group(:user_id)
                              .having('COUNT(*) > 5')
                              .count

    failed_logins.each do |user_id, count|
      user = Provider.find_by(id: user_id)
      suspicious_patterns << {
        type: 'multiple_failed_logins',
        user: user&.full_name || "Unknown (ID: #{user_id})",
        count: count,
        severity: 'high',
        recommendation: 'Review account security and consider temporary lockout'
      }
    end

    # Unusual after-hours access
    after_hours_access = recent_logs.joins(:user)
                                   .where("EXTRACT(hour FROM audit_logs.created_at) NOT BETWEEN 6 AND 18")
                                   .where("details->>'patient_access' = 'true'")
                                   .group('providers.id', 'providers.first_name', 'providers.last_name')
                                   .having('COUNT(*) > 10')
                                   .count

    after_hours_access.each do |(user_id, first_name, last_name), count|
      suspicious_patterns << {
        type: 'after_hours_access',
        user: "#{first_name} #{last_name}",
        count: count,
        severity: 'medium',
        recommendation: 'Review necessity of after-hours patient record access'
      }
    end

    # Bulk data exports
    bulk_exports = recent_logs.where(action: 'data_export')
                             .where("(details->>'record_count')::int > 100")
                             .includes(:user)

    bulk_exports.each do |log|
      suspicious_patterns << {
        type: 'bulk_data_export',
        user: log.user&.full_name || 'Unknown',
        record_count: log.details['record_count'],
        export_type: log.details['export_type'],
        severity: 'high',
        timestamp: log.created_at,
        recommendation: 'Verify authorization for large data export'
      }
    end

    # Unauthorized access attempts
    unauthorized_attempts = recent_logs.where(action: 'unauthorized_access_attempt')
                                      .includes(:user)
                                      .order(created_at: :desc)
                                      .limit(50)

    unauthorized_attempts.each do |log|
      suspicious_patterns << {
        type: 'unauthorized_access',
        user: log.user&.full_name || 'Unknown',
        attempted_action: log.details['attempted_action'],
        resource_type: log.details['resource_type'],
        severity: 'high',
        timestamp: log.created_at,
        recommendation: 'Investigate access attempt and review user permissions'
      }
    end

    {
      analysis_period: "#{start_date.to_date} to #{Date.current}",
      total_suspicious_events: suspicious_patterns.count,
      high_severity_count: suspicious_patterns.count { |p| p[:severity] == 'high' },
      medium_severity_count: suspicious_patterns.count { |p| p[:severity] == 'medium' },
      patterns: suspicious_patterns.sort_by { |p| p[:severity] == 'high' ? 0 : 1 }
    }
  end

  private

  def build_audit_details
    base_details = {
      timestamp: Time.current.iso8601,
      user_id: user&.id,
      user_name: user&.full_name,
      resource_type: resource&.class&.name,
      resource_id: resource&.id
    }

    # Add HIPAA relevance flag
    base_details[:hipaa_relevant] = hipaa_relevant_event?

    # Add patient information if applicable
    if resource.respond_to?(:patient)
      base_details[:patient_id] = resource.patient&.id
      base_details[:patient_mrn] = resource.patient&.medical_record_number
    elsif resource.is_a?(Patient)
      base_details[:patient_id] = resource.id
      base_details[:patient_mrn] = resource.medical_record_number
    end

    # Merge with provided details
    base_details.merge(details)
  end

  def hipaa_relevant_event?
    return true if details[:hipaa_relevant]
    return true if resource.is_a?(Patient)
    return true if resource.respond_to?(:patient) && resource.patient
    return true if action.to_s.include?('patient')
    return true if action.to_s.in?(%w[login logout data_export record_modification])
    
    false
  end

  def critical_event?
    return true if details[:critical]
    return true if details[:security_violation]
    return true if details[:requires_immediate_attention]
    return true if action.to_s.in?(%w[unauthorized_access_attempt critical_value_review])
    
    false
  end

  def handle_critical_events(audit_log)
    # In a real implementation, this would integrate with notification systems
    # For now, we'll log the critical event
    Rails.logger.warn "CRITICAL AUDIT EVENT: #{audit_log.action} by #{audit_log.user&.full_name} at #{audit_log.created_at}"
    
    # Could send alerts to administrators, create tickets, etc.
  end

  def self.count_by_action(scope, action)
    scope.where(action: action).count
  end

  def self.user_activity_summary(scope)
    scope.joins(:user)
         .group('providers.id', 'providers.first_name', 'providers.last_name')
         .count
         .map do |(user_id, first_name, last_name), count|
      {
        user_id: user_id,
        name: "#{first_name} #{last_name}",
        activity_count: count
      }
    end
  end

  def self.security_events_summary(scope)
    security_actions = %w[login_failure unauthorized_access_attempt data_export]
    
    security_events = scope.where(action: security_actions)
                          .group(:action)
                          .count

    {
      total_security_events: security_events.values.sum,
      by_type: security_events,
      requires_review: security_events.any? { |_, count| count > 0 }
    }
  end

  def self.generate_audit_recommendations(scope)
    recommendations = []

    # Check for high-volume users
    high_volume_users = user_activity_summary(scope)
                       .select { |user| user[:activity_count] > 1000 }

    if high_volume_users.any?
      recommendations << {
        type: 'high_volume_access',
        message: "#{high_volume_users.count} users have very high activity levels",
        action: 'Review access patterns for appropriateness'
      }
    end

    # Check for security events
    security_events = scope.where(
      action: %w[login_failure unauthorized_access_attempt]
    ).count

    if security_events > 0
      recommendations << {
        type: 'security_concerns',
        message: "#{security_events} security-related events detected",
        action: 'Review and investigate security events'
      }
    end

    recommendations
  end

  def self.patient_access_history(patient_id, start_date, end_date)
    patient = Patient.find(patient_id)
    
    access_logs = AuditLog.where(
      auditable: patient,
      created_at: start_date..end_date
    ).or(
      AuditLog.where(
        "details->>'patient_id' = ?", patient_id.to_s
      ).where(created_at: start_date..end_date)
    ).includes(:user).order(created_at: :desc)

    {
      patient_mrn: patient.medical_record_number,
      patient_name: patient.full_name,
      total_access_events: access_logs.count,
      access_history: access_logs.limit(100).map do |log|
        {
          timestamp: log.created_at,
          user: log.user&.full_name || 'System',
          action: log.action,
          details: log.details.except('patient_id', 'patient_mrn') # Remove redundant info
        }
      end
    }
  end

  def self.hipaa_relevant_record?(record)
    record.is_a?(Patient) || 
    record.respond_to?(:patient) ||
    record.class.name.in?(%w[Encounter Observation Medication Appointment])
  end
end