# frozen_string_literal: true

# == Schema Information
#
# Table name: encounters
#
#  id                    :bigint           not null, primary key
#  encounter_id          :string           not null
#  patient_id            :bigint           not null
#  provider_id           :bigint           not null
#  encounter_type        :string           not null
#  status                :string           not null, default("planned")
#  priority              :string           default("routine")
#  start_time            :datetime
#  end_time              :datetime
#  duration_minutes      :integer
#  location              :string
#  department            :string
#  reason_for_visit      :text
#  chief_complaint       :text
#  history_present_illness :text
#  review_of_systems     :text
#  past_medical_history  :text
#  family_history        :text
#  social_history        :text
#  physical_examination  :text
#  assessment            :text
#  plan                  :text
#  instructions          :text
#  follow_up_required    :boolean          default(FALSE)
#  follow_up_date        :date
#  diagnosis_codes       :text             # ICD-10 codes JSON array
#  procedure_codes       :text             # CPT codes JSON array
#  billing_notes         :text
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  fhir_id               :string
#
# Indexes
#
#  index_encounters_on_encounter_id  (encounter_id) UNIQUE
#  index_encounters_on_fhir_id       (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_encounters_on_patient_id    (patient_id)
#  index_encounters_on_provider_id   (provider_id)
#  index_encounters_on_start_time    (start_time)
#  index_encounters_on_status        (status)
#
# Foreign Keys
#
#  fk_rails_... (patient_id => patients.id)
#  fk_rails_... (provider_id => providers.id)
#

class Encounter < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Constants
  ENCOUNTER_TYPES = %w[
    ambulatory emergency inpatient home_health virtual telehealth
    urgent_care preventive follow_up consultation emergency_department
    observation short_stay
  ].freeze

  STATUSES = %w[
    planned arrived in_progress on_hold finished cancelled
    entered_in_error unknown
  ].freeze

  PRIORITIES = %w[
    routine urgent asap stat
  ].freeze

  # Associations
  belongs_to :patient
  belongs_to :provider
  has_many :observations, dependent: :destroy
  has_many :medications, dependent: :restrict_with_error
  has_many :soap_notes, dependent: :destroy
  has_many :audit_logs, as: :auditable, dependent: :destroy
  has_one_attached :encounter_document

  # Validations
  validates :encounter_id, presence: true, uniqueness: true,
            format: { with: /\A[A-Z]{2}\d{8}\z/, message: 'must be format like EN12345678' }
  validates :encounter_type, presence: true, inclusion: { in: ENCOUNTER_TYPES }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :priority, inclusion: { in: PRIORITIES }
  validates :start_time, presence: true, if: -> { status.in?(%w[arrived in_progress finished]) }
  validates :end_time, presence: true, if: -> { status == 'finished' }
  validates :duration_minutes, presence: true, numericality: { greater_than: 0 }, 
            if: -> { start_time.present? && end_time.present? }
  validates :location, presence: true
  validates :department, presence: true
  validates :reason_for_visit, presence: true, length: { minimum: 5, maximum: 1000 }
  validates :chief_complaint, presence: true, length: { minimum: 5, maximum: 1000 }
  validates :follow_up_date, presence: true, if: :follow_up_required?
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Custom validations
  validate :end_time_after_start_time
  validate :follow_up_date_in_future, if: :follow_up_required?
  validate :soap_documentation_completeness, if: -> { status == 'finished' }
  validate :provider_can_see_patient

  # Scopes
  scope :active, -> { where.not(status: %w[cancelled entered_in_error]) }
  scope :completed, -> { where(status: 'finished') }
  scope :in_progress, -> { where(status: %w[arrived in_progress]) }
  scope :today, -> { where(start_time: Date.current.beginning_of_day..Date.current.end_of_day) }
  scope :this_week, -> { where(start_time: Date.current.beginning_of_week..Date.current.end_of_week) }
  scope :by_patient, ->(patient_id) { where(patient_id: patient_id) }
  scope :by_provider, ->(provider_id) { where(provider_id: provider_id) }
  scope :by_type, ->(encounter_type) { where(encounter_type: encounter_type) }
  scope :by_status, ->(status) { where(status: status) }
  scope :requiring_follow_up, -> { where(follow_up_required: true) }
  scope :overdue_follow_up, -> { requiring_follow_up.where('follow_up_date < ?', Date.current) }

  # Callbacks
  before_create :generate_encounter_id, if: -> { encounter_id.blank? }
  before_save :calculate_duration
  before_save :parse_diagnosis_codes
  before_save :parse_procedure_codes
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?

  # JSON attributes for diagnosis and procedure codes
  serialize :diagnosis_codes, coder: JSON, type: Array
  serialize :procedure_codes, coder: JSON, type: Array

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    joins(:patient)
      .where(
        'encounters.encounter_id LIKE ? OR encounters.reason_for_visit ILIKE ? OR 
         encounters.chief_complaint ILIKE ? OR patients.first_name ILIKE ? OR 
         patients.last_name ILIKE ?',
        "%#{query}%", "%#{query}%", "%#{query}%", "%#{query}%", "%#{query}%"
      )
  end

  def self.generate_encounter_id
    loop do
      id = "EN#{SecureRandom.random_number(99999999).to_s.rjust(8, '0')}"
      break id unless exists?(encounter_id: id)
    end
  end

  def self.average_duration_by_type
    completed
      .group(:encounter_type)
      .average(:duration_minutes)
      .transform_values { |v| v&.round(2) }
  end

  # Instance methods
  def duration_formatted
    return 'Not completed' unless duration_minutes.present?
    
    hours = duration_minutes / 60
    minutes = duration_minutes % 60
    
    if hours > 0
      "#{hours}h #{minutes}m"
    else
      "#{minutes}m"
    end
  end

  def is_active?
    !status.in?(%w[cancelled entered_in_error finished])
  end

  def is_completed?
    status == 'finished'
  end

  def is_overdue?
    follow_up_required? && follow_up_date.present? && follow_up_date < Date.current
  end

  def soap_complete?
    [
      history_present_illness,
      review_of_systems,
      physical_examination,
      assessment,
      plan
    ].all?(&:present?)
  end

  def has_diagnosis_codes?
    diagnosis_codes.present? && diagnosis_codes.any?
  end

  def has_procedure_codes?
    procedure_codes.present? && procedure_codes.any?
  end

  def primary_diagnosis
    return nil unless has_diagnosis_codes?
    
    diagnosis_codes.first
  end

  def diagnostic_summary
    return 'No diagnoses recorded' unless has_diagnosis_codes?
    
    diagnosis_codes.join(', ')
  end

  def procedure_summary
    return 'No procedures recorded' unless has_procedure_codes?
    
    procedure_codes.join(', ')
  end

  def encounter_summary
    "#{encounter_type.titleize} visit for #{chief_complaint} on #{start_time&.strftime('%B %d, %Y')}"
  end

  def can_be_edited_by?(user_provider)
    return false if status == 'finished'
    
    provider_id == user_provider.id || user_provider.supervised_providers.exists?(id: provider_id)
  end

  def start_encounter!
    return false unless status.in?(%w[planned arrived])
    
    update!(
      status: 'in_progress',
      start_time: Time.current
    )
  end

  def finish_encounter!
    return false unless status == 'in_progress'
    return false unless soap_complete?
    
    update!(
      status: 'finished',
      end_time: Time.current
    )
  end

  def cancel_encounter!(reason = nil)
    return false if status == 'finished'
    
    update!(status: 'cancelled')
    audit_logs.create!(
      action: 'cancel',
      user: Current.user,
      details: { reason: reason, timestamp: Time.current }
    )
  end

  def to_fhir
    FhirMapperService.new(self).to_encounter_resource
  end

  def create_soap_note!
    soap_notes.create!(
      subjective: "Chief Complaint: #{chief_complaint}\nHPI: #{history_present_illness}",
      objective: "Physical Exam: #{physical_examination}\nReview of Systems: #{review_of_systems}",
      assessment: assessment,
      plan: plan,
      provider: provider
    )
  end

  def patient_age_at_encounter
    return nil unless start_time.present?
    
    patient.age_at_date(start_time.to_date)
  end

  def billing_ready?
    is_completed? && has_diagnosis_codes? && has_procedure_codes?
  end

  private

  def generate_encounter_id
    self.encounter_id = self.class.generate_encounter_id
  end

  def calculate_duration
    return unless start_time.present? && end_time.present?
    
    self.duration_minutes = ((end_time - start_time) / 1.minute).round
  end

  def parse_diagnosis_codes
    return unless diagnosis_codes.is_a?(String) && diagnosis_codes.present?
    
    self.diagnosis_codes = diagnosis_codes.split(',').map(&:strip).reject(&:empty?)
  end

  def parse_procedure_codes
    return unless procedure_codes.is_a?(String) && procedure_codes.present?
    
    self.procedure_codes = procedure_codes.split(',').map(&:strip).reject(&:empty?)
  end

  def create_audit_log
    changes_data = saved_changes.except('updated_at', 'created_at')
    return if changes_data.empty?

    audit_logs.create!(
      action: persisted? ? 'update' : 'create',
      user: Current.user,
      details: {
        changed_attributes: changes_data.keys,
        timestamp: Time.current
      }
    )
  end

  def end_time_after_start_time
    return unless start_time.present? && end_time.present?
    
    errors.add(:end_time, 'must be after start time') if end_time <= start_time
  end

  def follow_up_date_in_future
    return unless follow_up_date.present?
    
    errors.add(:follow_up_date, 'must be in the future') if follow_up_date <= Date.current
  end

  def soap_documentation_completeness
    missing_sections = []
    
    missing_sections << 'History of Present Illness' if history_present_illness.blank?
    missing_sections << 'Physical Examination' if physical_examination.blank?
    missing_sections << 'Assessment' if assessment.blank?
    missing_sections << 'Plan' if plan.blank?
    
    if missing_sections.any?
      errors.add(:base, "SOAP documentation incomplete. Missing: #{missing_sections.join(', ')}")
    end
  end

  def provider_can_see_patient
    return unless provider.present? && patient.present?
    
    unless provider.can_see_patient?(patient)
      errors.add(:provider, 'does not have permission to see this patient')
    end
  end
end