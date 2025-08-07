# frozen_string_literal: true

class ObservationSerializer
  include JSONAPI::Serializer

  attributes :observation_id, :observation_type, :category, :code, :code_system,
             :display_name, :value_type, :value_quantity, :value_string,
             :value_boolean, :value_datetime, :unit, :reference_range_low,
             :reference_range_high, :interpretation, :status, :effective_datetime,
             :performer_notes, :method_used, :specimen_type, :body_site,
             :critical, :abnormal, :created_at, :updated_at

  attribute :display_value do |observation|
    observation.display_value
  end

  attribute :numeric_value do |observation|
    observation.numeric_value
  end

  attribute :is_within_reference_range do |observation|
    observation.is_within_reference_range?
  end

  attribute :reference_range_display do |observation|
    observation.reference_range_display
  end

  attribute :clinical_significance do |observation|
    observation.clinical_significance
  end

  attribute :patient, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |observation|
    {
      id: observation.patient.id,
      name: observation.patient.full_name,
      mrn: observation.patient.medical_record_number
    }
  end

  attribute :provider, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |observation|
    {
      id: observation.provider.id,
      name: observation.provider.full_name,
      role: observation.provider.role
    }
  end

  attribute :encounter, if: Proc.new { |record, params|
    params && params[:include_relationships] && record.encounter
  } do |observation|
    {
      id: observation.encounter.id,
      encounter_id: observation.encounter.encounter_id,
      date: observation.encounter.start_time&.to_date
    }
  end
end