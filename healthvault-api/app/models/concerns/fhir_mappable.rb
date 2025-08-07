# frozen_string_literal: true

module FhirMappable
  extend ActiveSupport::Concern

  included do
    validates :fhir_id, uniqueness: true, allow_blank: true
  end

  def generate_fhir_id
    self.fhir_id ||= "#{self.class.name.downcase}-#{SecureRandom.uuid}"
  end

  def fhir_resource_type
    self.class.name
  end

  def to_fhir_hash
    {
      resourceType: fhir_resource_type,
      id: fhir_id || id.to_s,
      meta: {
        lastUpdated: updated_at.iso8601,
        profile: ["http://hl7.org/fhir/StructureDefinition/#{fhir_resource_type}"]
      }
    }
  end
end