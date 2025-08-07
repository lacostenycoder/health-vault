# frozen_string_literal: true

class PatientSerializer
  include JSONAPI::Serializer

  attributes :medical_record_number, :first_name, :middle_name, :last_name,
             :date_of_birth, :gender, :phone_primary, :phone_secondary,
             :email, :address_line1, :address_line2, :city, :state,
             :zip_code, :country, :emergency_contact_name, :emergency_contact_phone,
             :emergency_contact_relationship, :insurance_provider,
             :insurance_policy_number, :insurance_group_number,
             :primary_language, :marital_status, :occupation, :race,
             :ethnicity, :religion, :allergies, :medical_history,
             :current_medications, :active, :created_at, :updated_at

  attribute :full_name do |patient|
    patient.full_name
  end

  attribute :age do |patient|
    patient.age
  end

  attribute :primary_address do |patient|
    patient.primary_address
  end

  attribute :formatted_phone do |patient|
    patient.formatted_phone_primary
  end

  attribute :masked_ssn do |patient|
    patient.masked_ssn
  end

  attribute :has_complete_contact_info do |patient|
    patient.has_complete_contact_info?
  end

  attribute :has_insurance do |patient|
    patient.has_insurance?
  end

  attribute :known_allergies do |patient|
    patient.known_allergies
  end

  # Conditional attributes based on serialization options
  attribute :preferred_provider, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |patient|
    if patient.preferred_provider
      {
        id: patient.preferred_provider.id,
        name: patient.preferred_provider.full_name,
        department: patient.preferred_provider.department
      }
    end
  end

  attribute :recent_encounters, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |patient|
    patient.recent_encounters.map do |encounter|
      {
        id: encounter.id,
        encounter_id: encounter.encounter_id,
        date: encounter.start_time&.to_date,
        type: encounter.encounter_type,
        provider: encounter.provider.full_name,
        status: encounter.status
      }
    end
  end

  attribute :active_medications_count, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |patient|
    patient.active_medications.count
  end
end