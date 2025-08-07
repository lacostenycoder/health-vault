# frozen_string_literal: true

class ProviderSerializer
  include JSONAPI::Serializer

  attributes :provider_id, :first_name, :middle_name, :last_name, :title,
             :credentials, :role, :license_number, :license_state,
             :license_expiry, :npi_number, :email, :phone, :department,
             :hire_date, :active, :can_prescribe, :accepts_new_patients,
             :office_location, :office_hours, :biography, :education,
             :created_at, :updated_at

  attribute :full_name do |provider|
    provider.full_name
  end

  attribute :display_name do |provider|
    provider.display_name
  end

  attribute :specialty_list do |provider|
    provider.specialty_list
  end

  attribute :languages_list do |provider|
    provider.languages_list
  end

  attribute :is_active do |provider|
    provider.is_active?
  end

  attribute :license_valid do |provider|
    provider.license_valid?
  end

  attribute :years_of_experience do |provider|
    provider.years_of_experience
  end

  attribute :patient_load do |provider|
    provider.patient_load
  end

  # Conditional attributes
  attribute :supervisor, if: Proc.new { |record, params|
    params && params[:include_relationships] && record.supervisor
  } do |provider|
    {
      id: provider.supervisor.id,
      name: provider.supervisor.full_name,
      role: provider.supervisor.role
    }
  end

  attribute :supervised_providers, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |provider|
    provider.supervised_providers.map do |supervised|
      {
        id: supervised.id,
        name: supervised.full_name,
        role: supervised.role,
        department: supervised.department
      }
    end
  end

  attribute :upcoming_appointments, if: Proc.new { |record, params|
    params && params[:include_relationships]
  } do |provider|
    provider.upcoming_appointments(7).count
  end
end