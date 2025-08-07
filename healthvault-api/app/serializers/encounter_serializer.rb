# frozen_string_literal: true

class EncounterSerializer
  include JSONAPI::Serializer

  attributes :encounter_id, :encounter_type, :status, :priority, :start_time,
             :end_time, :duration_minutes, :location, :department,
             :reason_for_visit, :chief_complaint, :history_present_illness,
             :review_of_systems, :assessment, :plan, :instructions,
             :follow_up_required, :follow_up_date, :diagnosis_codes,
             :procedure_codes, :created_at, :updated_at

  attribute :duration_formatted do |encounter|
    encounter.duration_formatted
  end

  attribute :encounter_summary do |encounter|
    encounter.encounter_summary
  end

  attribute :is_active do |encounter|
    encounter.is_active?
  end

  attribute :is_completed do |encounter|
    encounter.is_completed?
  end

  attribute :soap_complete do |encounter|
    encounter.soap_complete?
  end

  attribute :patient_age_at_encounter do |encounter|
    encounter.patient_age_at_encounter
  end

  attribute :patient, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |encounter|
    {
      id: encounter.patient.id,
      name: encounter.patient.full_name,
      mrn: encounter.patient.medical_record_number,
      age: encounter.patient.age
    }
  end

  attribute :provider, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |encounter|
    {
      id: encounter.provider.id,
      name: encounter.provider.full_name,
      role: encounter.provider.role,
      department: encounter.provider.department
    }
  end
end