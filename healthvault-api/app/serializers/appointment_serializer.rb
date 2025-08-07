# frozen_string_literal: true

class AppointmentSerializer
  include JSONAPI::Serializer

  attributes :appointment_id, :appointment_type, :status, :priority, :scheduled_at,
             :duration_minutes, :end_time, :location, :room_number, :reason,
             :notes, :patient_instructions, :preparation_required,
             :telehealth, :meeting_url, :check_in_time, :check_out_time,
             :wait_time_minutes, :created_at, :updated_at

  attribute :appointment_summary do |appointment|
    appointment.appointment_summary
  end

  attribute :duration_formatted do |appointment|
    appointment.duration_formatted
  end

  attribute :is_upcoming do |appointment|
    appointment.is_upcoming?
  end

  attribute :is_today do |appointment|
    appointment.is_today?
  end

  attribute :time_until_appointment do |appointment|
    appointment.time_until_appointment
  end

  attribute :can_be_cancelled do |appointment|
    appointment.can_be_cancelled?
  end

  attribute :can_be_rescheduled do |appointment|
    appointment.can_be_rescheduled?
  end

  attribute :wait_time_formatted do |appointment|
    appointment.wait_time_formatted
  end

  attribute :patient, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |appointment|
    {
      id: appointment.patient.id,
      name: appointment.patient.full_name,
      mrn: appointment.patient.medical_record_number,
      phone: appointment.patient.formatted_phone_primary
    }
  end

  attribute :provider, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |appointment|
    {
      id: appointment.provider.id,
      name: appointment.provider.full_name,
      role: appointment.provider.role,
      department: appointment.provider.department
    }
  end
end