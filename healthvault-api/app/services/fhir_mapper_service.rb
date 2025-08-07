# frozen_string_literal: true

class FhirMapperService
  include Rails.application.routes.url_helpers

  attr_reader :resource

  def initialize(resource)
    @resource = resource
  end

  def to_patient_resource
    return unless resource.is_a?(Patient)

    {
      resourceType: 'Patient',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/Patient']
      },
      identifier: patient_identifiers,
      active: resource.active?,
      name: patient_names,
      telecom: patient_telecom,
      gender: fhir_gender(resource.gender),
      birthDate: resource.date_of_birth.iso8601,
      address: patient_addresses,
      maritalStatus: fhir_marital_status(resource.marital_status),
      contact: patient_contacts,
      communication: patient_communications,
      generalPractitioner: patient_general_practitioner,
      extension: patient_extensions
    }.compact
  end

  def to_practitioner_resource
    return unless resource.is_a?(Provider)

    {
      resourceType: 'Practitioner',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/Practitioner']
      },
      identifier: practitioner_identifiers,
      active: resource.is_active?,
      name: practitioner_names,
      telecom: practitioner_telecom,
      qualification: practitioner_qualifications,
      communication: practitioner_communications
    }.compact
  end

  def to_encounter_resource
    return unless resource.is_a?(Encounter)

    {
      resourceType: 'Encounter',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/Encounter']
      },
      identifier: encounter_identifiers,
      status: fhir_encounter_status(resource.status),
      class: fhir_encounter_class(resource.encounter_type),
      type: encounter_types,
      priority: fhir_priority(resource.priority),
      subject: patient_reference(resource.patient),
      participant: encounter_participants,
      period: encounter_period,
      reasonCode: encounter_reason_codes,
      diagnosis: encounter_diagnoses,
      location: encounter_locations
    }.compact
  end

  def to_observation_resource
    return unless resource.is_a?(Observation)

    {
      resourceType: 'Observation',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/Observation']
      },
      identifier: observation_identifiers,
      status: fhir_observation_status(resource.status),
      category: observation_categories,
      code: observation_code,
      subject: patient_reference(resource.patient),
      encounter: encounter_reference(resource.encounter),
      effectiveDateTime: resource.effective_datetime.iso8601,
      issued: resource.issued_datetime&.iso8601,
      performer: observation_performers,
      valueQuantity: observation_value_quantity,
      valueString: resource.value_string,
      valueBoolean: resource.value_boolean,
      valueDateTime: resource.value_datetime&.iso8601,
      interpretation: observation_interpretation,
      referenceRange: observation_reference_ranges,
      note: observation_notes
    }.compact
  end

  def to_medication_resource
    return unless resource.is_a?(Medication)

    {
      resourceType: 'MedicationRequest',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/MedicationRequest']
      },
      identifier: medication_identifiers,
      status: fhir_medication_status(resource.status),
      intent: 'order',
      category: medication_categories,
      medicationCodeableConcept: medication_codes,
      subject: patient_reference(resource.patient),
      encounter: encounter_reference(resource.encounter),
      authoredOn: resource.prescribed_date.iso8601,
      requester: provider_reference(resource.prescribed_by),
      reasonCode: medication_reason_codes,
      dosageInstruction: medication_dosage_instructions,
      dispenseRequest: medication_dispense_request,
      substitution: medication_substitution
    }.compact
  end

  def to_appointment_resource
    return unless resource.is_a?(Appointment)

    {
      resourceType: 'Appointment',
      id: resource.fhir_id || resource.id.to_s,
      meta: {
        lastUpdated: resource.updated_at.iso8601,
        profile: ['http://hl7.org/fhir/StructureDefinition/Appointment']
      },
      identifier: appointment_identifiers,
      status: fhir_appointment_status(resource.status),
      serviceCategory: appointment_service_categories,
      serviceType: appointment_service_types,
      specialty: appointment_specialties,
      appointmentType: appointment_types,
      reasonCode: appointment_reason_codes,
      priority: resource.priority == 'routine' ? 1 : 2,
      description: resource.reason,
      start: resource.scheduled_at.iso8601,
      end: resource.end_time.iso8601,
      minutesDuration: resource.duration_minutes,
      created: resource.created_at.iso8601,
      comment: resource.notes,
      patientInstruction: resource.patient_instructions,
      participant: appointment_participants
    }.compact
  end

  private

  # Patient helper methods
  def patient_identifiers
    identifiers = [
      {
        use: 'usual',
        type: {
          coding: [
            {
              system: 'http://terminology.hl7.org/CodeSystem/v2-0203',
              code: 'MR',
              display: 'Medical Record Number'
            }
          ]
        },
        system: 'http://healthvault.local/patient-mrn',
        value: resource.medical_record_number
      }
    ]

    if resource.ssn.present?
      identifiers << {
        use: 'official',
        type: {
          coding: [
            {
              system: 'http://terminology.hl7.org/CodeSystem/v2-0203',
              code: 'SS',
              display: 'Social Security Number'
            }
          ]
        },
        system: 'http://hl7.org/fhir/sid/us-ssn',
        value: resource.ssn
      }
    end

    identifiers
  end

  def patient_names
    [{
      use: 'official',
      family: resource.last_name,
      given: [resource.first_name, resource.middle_name].compact
    }]
  end

  def patient_telecom
    telecom = []
    
    if resource.phone_primary.present?
      telecom << {
        system: 'phone',
        value: resource.phone_primary,
        use: 'home'
      }
    end

    if resource.phone_secondary.present?
      telecom << {
        system: 'phone',
        value: resource.phone_secondary,
        use: 'work'
      }
    end

    if resource.email.present?
      telecom << {
        system: 'email',
        value: resource.email,
        use: 'home'
      }
    end

    telecom
  end

  def patient_addresses
    return [] unless resource.address_line1.present?

    [{
      use: 'home',
      line: [resource.address_line1, resource.address_line2].compact,
      city: resource.city,
      state: resource.state,
      postalCode: resource.zip_code,
      country: resource.country
    }]
  end

  def patient_contacts
    return [] unless resource.emergency_contact_name.present?

    [{
      relationship: [
        {
          coding: [
            {
              system: 'http://terminology.hl7.org/CodeSystem/v2-0131',
              code: 'EP',
              display: 'Emergency contact person'
            }
          ]
        }
      ],
      name: {
        text: resource.emergency_contact_name
      },
      telecom: resource.emergency_contact_phone.present? ? [
        {
          system: 'phone',
          value: resource.emergency_contact_phone
        }
      ] : []
    }]
  end

  def patient_communications
    return [] unless resource.primary_language.present?

    [{
      language: {
        coding: [
          {
            system: 'urn:ietf:bcp:47',
            code: resource.primary_language,
            display: language_display(resource.primary_language)
          }
        ]
      },
      preferred: true
    }]
  end

  def patient_general_practitioner
    return [] unless resource.preferred_provider.present?

    [provider_reference(resource.preferred_provider)]
  end

  def patient_extensions
    extensions = []

    if resource.race.present?
      extensions << {
        url: 'http://hl7.org/fhir/us/core/StructureDefinition/us-core-race',
        extension: [
          {
            url: 'ombCategory',
            valueCoding: {
              system: 'urn:oid:2.16.840.1.113883.6.238',
              code: race_code(resource.race),
              display: resource.race.humanize
            }
          }
        ]
      }
    end

    if resource.ethnicity.present?
      extensions << {
        url: 'http://hl7.org/fhir/us/core/StructureDefinition/us-core-ethnicity',
        extension: [
          {
            url: 'ombCategory',
            valueCoding: {
              system: 'urn:oid:2.16.840.1.113883.6.238',
              code: ethnicity_code(resource.ethnicity),
              display: resource.ethnicity.humanize
            }
          }
        ]
      }
    end

    extensions
  end

  # Provider helper methods
  def practitioner_identifiers
    identifiers = [
      {
        use: 'usual',
        system: 'http://healthvault.local/provider-id',
        value: resource.provider_id
      }
    ]

    if resource.npi_number.present?
      identifiers << {
        use: 'official',
        type: {
          coding: [
            {
              system: 'http://terminology.hl7.org/CodeSystem/v2-0203',
              code: 'NPI',
              display: 'National Provider Identifier'
            }
          ]
        },
        system: 'http://hl7.org/fhir/sid/us-npi',
        value: resource.npi_number
      }
    end

    identifiers
  end

  def practitioner_names
    [{
      use: 'official',
      prefix: [resource.title].compact,
      family: resource.last_name,
      given: [resource.first_name, resource.middle_name].compact,
      suffix: [resource.credentials].compact
    }]
  end

  def practitioner_telecom
    telecom = []

    if resource.email.present?
      telecom << {
        system: 'email',
        value: resource.email,
        use: 'work'
      }
    end

    if resource.phone.present?
      telecom << {
        system: 'phone',
        value: resource.phone,
        use: 'work'
      }
    end

    telecom
  end

  def practitioner_qualifications
    qualifications = []

    if resource.license_number.present?
      qualifications << {
        identifier: [
          {
            use: 'official',
            system: "http://hl7.org/fhir/sid/us-state-license/#{resource.license_state}",
            value: resource.license_number
          }
        ],
        code: {
          coding: [
            {
              system: 'http://terminology.hl7.org/CodeSystem/v2-0360',
              code: 'MD',
              display: 'Doctor of Medicine'
            }
          ]
        },
        period: {
          end: resource.license_expiry&.iso8601
        }
      }
    end

    qualifications
  end

  def practitioner_communications
    return [] unless resource.languages_spoken.present?

    resource.languages_list.map do |language|
      {
        coding: [
          {
            system: 'urn:ietf:bcp:47',
            code: language.downcase,
            display: language_display(language)
          }
        ]
      }
    end
  end

  # Reference helper methods
  def patient_reference(patient)
    return unless patient

    {
      reference: "Patient/#{patient.fhir_id || patient.id}",
      display: patient.full_name
    }
  end

  def provider_reference(provider)
    return unless provider

    {
      reference: "Practitioner/#{provider.fhir_id || provider.id}",
      display: provider.full_name
    }
  end

  def encounter_reference(encounter)
    return unless encounter

    {
      reference: "Encounter/#{encounter.fhir_id || encounter.id}",
      display: encounter.encounter_summary
    }
  end

  # Status mapping methods
  def fhir_gender(gender)
    case gender
    when 'male' then 'male'
    when 'female' then 'female'
    when 'other' then 'other'
    else 'unknown'
    end
  end

  def fhir_marital_status(status)
    return unless status

    code = case status
           when 'single' then 'S'
           when 'married' then 'M'
           when 'divorced' then 'D'
           when 'widowed' then 'W'
           when 'separated' then 'L'
           else 'UNK'
           end

    {
      coding: [
        {
          system: 'http://terminology.hl7.org/CodeSystem/v3-MaritalStatus',
          code: code,
          display: status&.humanize
        }
      ]
    }
  end

  def fhir_encounter_status(status)
    case status
    when 'planned' then 'planned'
    when 'arrived' then 'arrived'
    when 'in_progress' then 'in-progress'
    when 'on_hold' then 'onhold'
    when 'finished' then 'finished'
    when 'cancelled' then 'cancelled'
    when 'entered_in_error' then 'entered-in-error'
    else 'unknown'
    end
  end

  def fhir_appointment_status(status)
    case status
    when 'scheduled' then 'booked'
    when 'confirmed' then 'booked'
    when 'arrived' then 'arrived'
    when 'in_progress' then 'fulfilled'
    when 'completed' then 'fulfilled'
    when 'cancelled' then 'cancelled'
    when 'no_show' then 'noshow'
    else 'booked'
    end
  end

  # Utility methods
  def language_display(code)
    languages = {
      'en' => 'English',
      'es' => 'Spanish',
      'fr' => 'French',
      'de' => 'German',
      'it' => 'Italian',
      'pt' => 'Portuguese',
      'zh' => 'Chinese',
      'ja' => 'Japanese',
      'ko' => 'Korean',
      'ar' => 'Arabic'
    }
    languages[code.downcase] || code.humanize
  end

  def race_code(race)
    race_codes = {
      'american_indian_alaska_native' => '1002-5',
      'asian' => '2028-9',
      'black_african_american' => '2054-5',
      'native_hawaiian_pacific_islander' => '2076-8',
      'white' => '2106-3',
      'other' => '2131-1'
    }
    race_codes[race] || '2131-1'
  end

  def ethnicity_code(ethnicity)
    case ethnicity
    when 'hispanic_latino' then '2135-2'
    when 'not_hispanic_latino' then '2186-5'
    else '2186-5'
    end
  end

  # Observation specific methods
  def observation_identifiers
    [{
      use: 'usual',
      system: 'http://healthvault.local/observation-id',
      value: resource.observation_id
    }]
  end

  def observation_categories
    [{
      coding: [
        {
          system: 'http://terminology.hl7.org/CodeSystem/observation-category',
          code: fhir_observation_category(resource.category),
          display: resource.category.humanize
        }
      ]
    }]
  end

  def observation_code
    {
      coding: [
        {
          system: "http://#{resource.code_system.downcase}.org",
          code: resource.code,
          display: resource.display_name
        }
      ]
    }
  end

  def fhir_observation_category(category)
    case category
    when 'vital_signs' then 'vital-signs'
    when 'laboratory' then 'laboratory'
    when 'imaging' then 'imaging'
    when 'procedure' then 'procedure'
    when 'social_history' then 'social-history'
    when 'exam' then 'exam'
    when 'assessment' then 'assessment'
    else 'survey'
    end
  end

  def fhir_observation_status(status)
    case status
    when 'registered' then 'registered'
    when 'preliminary' then 'preliminary'
    when 'final' then 'final'
    when 'amended' then 'amended'
    when 'corrected' then 'corrected'
    when 'cancelled' then 'cancelled'
    when 'entered_in_error' then 'entered-in-error'
    else 'unknown'
    end
  end

  # Additional methods would continue here for other resource types...
  # This is a comprehensive but not exhaustive implementation
end