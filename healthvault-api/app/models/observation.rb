# frozen_string_literal: true

# == Schema Information
#
# Table name: observations
#
#  id                 :bigint           not null, primary key
#  observation_id     :string           not null
#  patient_id         :bigint           not null
#  provider_id        :bigint           not null
#  encounter_id       :bigint
#  observation_type   :string           not null
#  category           :string           not null
#  code               :string           not null
#  code_system        :string           not null, default("LOINC")
#  display_name       :string           not null
#  value_type         :string           not null
#  value_quantity     :decimal(10,3)
#  value_string       :string
#  value_boolean      :boolean
#  value_datetime     :datetime
#  unit               :string
#  reference_range_low :decimal(10,3)
#  reference_range_high :decimal(10,3)
#  interpretation     :string
#  status             :string           not null, default("final")
#  effective_datetime :datetime         not null
#  issued_datetime    :datetime
#  performer_notes    :text
#  method_used        :string
#  specimen_type      :string
#  body_site          :string
#  critical           :boolean          default(FALSE)
#  abnormal           :boolean          default(FALSE)
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  fhir_id            :string
#
# Indexes
#
#  index_observations_on_abnormal         (abnormal)
#  index_observations_on_category         (category)
#  index_observations_on_code            (code)
#  index_observations_on_critical        (critical)
#  index_observations_on_effective_datetime (effective_datetime)
#  index_observations_on_encounter_id    (encounter_id)
#  index_observations_on_fhir_id         (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_observations_on_observation_id  (observation_id) UNIQUE
#  index_observations_on_observation_type (observation_type)
#  index_observations_on_patient_id      (patient_id)
#  index_observations_on_provider_id     (provider_id)
#  index_observations_on_status          (status)
#
# Foreign Keys
#
#  fk_rails_... (encounter_id => encounters.id)
#  fk_rails_... (patient_id => patients.id)
#  fk_rails_... (provider_id => providers.id)
#

class Observation < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Constants
  OBSERVATION_TYPES = %w[
    vital_signs laboratory_result imaging_result physical_exam_finding
    social_history procedure_result assessment_tool survey_response
  ].freeze

  CATEGORIES = %w[
    vital_signs laboratory imaging procedure social_history exam assessment survey
  ].freeze

  VALUE_TYPES = %w[
    quantity string boolean datetime coded_value ratio range
  ].freeze

  STATUSES = %w[
    registered preliminary final amended corrected cancelled
    entered_in_error unknown
  ].freeze

  INTERPRETATIONS = %w[
    normal abnormal high low critical panic_high panic_low
    better worse significant_change
  ].freeze

  # Associations
  belongs_to :patient
  belongs_to :provider
  belongs_to :encounter, optional: true
  has_many :audit_logs, as: :auditable, dependent: :destroy

  # Validations
  validates :observation_id, presence: true, uniqueness: true,
            format: { with: /\A[A-Z]{3}\d{8}\z/, message: 'must be format like OBS12345678' }
  validates :observation_type, presence: true, inclusion: { in: OBSERVATION_TYPES }
  validates :category, presence: true, inclusion: { in: CATEGORIES }
  validates :code, presence: true
  validates :code_system, presence: true, inclusion: { in: %w[LOINC SNOMED ICD10 CPT] }
  validates :display_name, presence: true, length: { minimum: 3, maximum: 200 }
  validates :value_type, presence: true, inclusion: { in: VALUE_TYPES }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :effective_datetime, presence: true
  validates :interpretation, inclusion: { in: INTERPRETATIONS }, allow_blank: true
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Value-specific validations
  validates :value_quantity, presence: true, numericality: true, if: -> { value_type == 'quantity' }
  validates :value_string, presence: true, if: -> { value_type == 'string' }
  validates :value_boolean, inclusion: { in: [true, false] }, if: -> { value_type == 'boolean' }
  validates :value_datetime, presence: true, if: -> { value_type == 'datetime' }
  validates :unit, presence: true, if: -> { value_type == 'quantity' && value_quantity.present? }

  # Reference range validations
  validates :reference_range_high, numericality: { greater_than: :reference_range_low }, 
            if: -> { reference_range_low.present? && reference_range_high.present? }

  # Custom validations
  validate :value_presence_by_type
  validate :reference_range_applicability
  validate :critical_value_logic
  validate :effective_datetime_not_future

  # Scopes
  scope :active, -> { where.not(status: %w[cancelled entered_in_error]) }
  scope :final, -> { where(status: 'final') }
  scope :critical, -> { where(critical: true) }
  scope :abnormal, -> { where(abnormal: true) }
  scope :by_category, ->(category) { where(category: category) }
  scope :by_type, ->(type) { where(observation_type: type) }
  scope :by_patient, ->(patient_id) { where(patient_id: patient_id) }
  scope :by_provider, ->(provider_id) { where(provider_id: provider_id) }
  scope :by_encounter, ->(encounter_id) { where(encounter_id: encounter_id) }
  scope :by_code, ->(code) { where(code: code) }
  scope :recent, ->(days = 30) { where('effective_datetime >= ?', days.days.ago) }
  scope :vitals, -> { where(category: 'vital_signs') }
  scope :labs, -> { where(category: 'laboratory') }
  scope :imaging, -> { where(category: 'imaging') }
  scope :today, -> { where(effective_datetime: Date.current.beginning_of_day..Date.current.end_of_day) }

  # Callbacks
  before_create :generate_observation_id, if: -> { observation_id.blank? }
  before_save :calculate_interpretation
  before_save :set_critical_flag
  before_save :set_abnormal_flag
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?
  after_save :notify_critical_values, if: :critical?

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    where(
      'observation_id LIKE ? OR display_name ILIKE ? OR code LIKE ? OR value_string ILIKE ?',
      "%#{query}%", "%#{query}%", "%#{query}%", "%#{query}%"
    )
  end

  def self.generate_observation_id
    loop do
      id = "OBS#{SecureRandom.random_number(99999999).to_s.rjust(8, '0')}"
      break id unless exists?(observation_id: id)
    end
  end

  def self.trending_values(patient_id, code, days = 30)
    where(patient_id: patient_id, code: code, value_type: 'quantity')
      .where('effective_datetime >= ?', days.days.ago)
      .order(:effective_datetime)
      .select(:effective_datetime, :value_quantity, :unit)
  end

  def self.latest_vitals(patient_id)
    vital_codes = {
      'blood_pressure_systolic' => '8480-6',
      'blood_pressure_diastolic' => '8462-4',
      'heart_rate' => '8867-4',
      'respiratory_rate' => '9279-1',
      'body_temperature' => '8310-5',
      'oxygen_saturation' => '59408-5',
      'height' => '8302-2',
      'weight' => '29463-7',
      'bmi' => '39156-5'
    }

    results = {}
    vital_codes.each do |vital_name, loinc_code|
      latest = vitals.where(patient_id: patient_id, code: loinc_code)
                    .order(effective_datetime: :desc)
                    .first
      results[vital_name] = latest if latest
    end
    results
  end

  # Instance methods
  def display_value
    case value_type
    when 'quantity'
      unit.present? ? "#{value_quantity} #{unit}" : value_quantity.to_s
    when 'string'
      value_string
    when 'boolean'
      value_boolean ? 'Yes' : 'No'
    when 'datetime'
      value_datetime&.strftime('%B %d, %Y at %I:%M %p')
    else
      'No value recorded'
    end
  end

  def numeric_value
    return nil unless value_type == 'quantity'
    
    value_quantity&.to_f
  end

  def is_within_reference_range?
    return nil unless has_reference_range? && numeric_value.present?
    
    numeric_value.between?(reference_range_low, reference_range_high)
  end

  def has_reference_range?
    reference_range_low.present? && reference_range_high.present?
  end

  def reference_range_display
    return 'Not applicable' unless has_reference_range?
    
    "#{reference_range_low} - #{reference_range_high} #{unit}"
  end

  def is_critical?
    critical
  end

  def is_abnormal?
    abnormal
  end

  def age_appropriate_for_patient?
    # Implement age-appropriate reference range logic here
    # This would typically involve checking against pediatric vs adult ranges
    true
  end

  def trending_direction(previous_observation)
    return nil unless previous_observation && numeric_value && previous_observation.numeric_value
    
    current_val = numeric_value
    previous_val = previous_observation.numeric_value
    
    return 'stable' if current_val == previous_val
    return 'increasing' if current_val > previous_val
    return 'decreasing' if current_val < previous_val
  end

  def clinical_significance
    return 'Critical - Immediate attention required' if critical?
    return 'Abnormal - Review recommended' if abnormal?
    return 'Normal' if is_within_reference_range?
    
    'Review required'
  end

  def to_fhir
    FhirMapperService.new(self).to_observation_resource
  end

  def mark_as_reviewed!(reviewer)
    audit_logs.create!(
      action: 'review',
      user: reviewer,
      details: {
        reviewed_at: Time.current,
        value: display_value,
        interpretation: interpretation
      }
    )
  end

  def can_be_amended?
    status.in?(%w[final preliminary])
  end

  def amend_observation!(new_value, reason, user)
    return false unless can_be_amended?
    
    transaction do
      original_value = display_value
      
      case value_type
      when 'quantity'
        self.value_quantity = new_value
      when 'string'
        self.value_string = new_value
      when 'boolean'
        self.value_boolean = new_value
      when 'datetime'
        self.value_datetime = new_value
      end
      
      self.status = 'amended'
      save!
      
      audit_logs.create!(
        action: 'amend',
        user: user,
        details: {
          original_value: original_value,
          new_value: display_value,
          reason: reason,
          amended_at: Time.current
        }
      )
    end
  end

  private

  def generate_observation_id
    self.observation_id = self.class.generate_observation_id
  end

  def calculate_interpretation
    return unless value_type == 'quantity' && has_reference_range? && value_quantity.present?
    
    self.interpretation = if value_quantity < reference_range_low
                           'low'
                         elsif value_quantity > reference_range_high
                           'high'
                         else
                           'normal'
                         end
  end

  def set_critical_flag
    return unless value_type == 'quantity' && value_quantity.present?
    
    # Define critical values for common lab tests (simplified version)
    critical_values = {
      '33747-0' => { low: 2.0, high: nil },     # Hemoglobin (g/dL)
      '777-3' => { low: 1000, high: 100000 },   # Platelet count
      '6768-6' => { low: 60, high: 200 },       # Creatinine (mg/dL)
      '2823-3' => { low: 2.5, high: 6.0 }       # Potassium (mEq/L)
    }
    
    if critical_values.key?(code)
      critical_range = critical_values[code]
      self.critical = (critical_range[:low] && value_quantity < critical_range[:low]) ||
                      (critical_range[:high] && value_quantity > critical_range[:high])
    end
  end

  def set_abnormal_flag
    if has_reference_range? && numeric_value.present?
      self.abnormal = !is_within_reference_range?
    else
      self.abnormal = interpretation.in?(%w[abnormal high low critical panic_high panic_low])
    end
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

  def notify_critical_values
    # This would integrate with your notification system
    # For now, we'll just create an audit log entry
    audit_logs.create!(
      action: 'critical_alert',
      user: provider,
      details: {
        patient_id: patient_id,
        observation_type: observation_type,
        value: display_value,
        timestamp: Time.current
      }
    )
  end

  def value_presence_by_type
    case value_type
    when 'quantity'
      errors.add(:value_quantity, 'is required for quantity type') if value_quantity.blank?
    when 'string'
      errors.add(:value_string, 'is required for string type') if value_string.blank?
    when 'boolean'
      errors.add(:value_boolean, 'is required for boolean type') if value_boolean.nil?
    when 'datetime'
      errors.add(:value_datetime, 'is required for datetime type') if value_datetime.blank?
    end
  end

  def reference_range_applicability
    return unless reference_range_low.present? || reference_range_high.present?
    
    unless value_type == 'quantity'
      errors.add(:base, 'Reference ranges only apply to quantity type observations')
    end
  end

  def critical_value_logic
    return unless critical
    
    if status.in?(%w[cancelled entered_in_error])
      errors.add(:critical, 'cannot be true for cancelled or error status')
    end
  end

  def effective_datetime_not_future
    return unless effective_datetime.present?
    
    errors.add(:effective_datetime, 'cannot be in the future') if effective_datetime > Time.current
  end
end