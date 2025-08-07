# frozen_string_literal: true

# == Schema Information
#
# Table name: medications
#
#  id                    :bigint           not null, primary key
#  medication_id         :string           not null
#  patient_id            :bigint           not null
#  prescribed_by_id      :bigint           not null
#  encounter_id          :bigint
#  medication_name       :string           not null
#  generic_name          :string
#  brand_name            :string
#  ndc_code             :string
#  rxnorm_code          :string
#  strength             :string           not null
#  dosage_form          :string           not null
#  route                :string           not null
#  frequency            :string           not null
#  dosage_instructions  :text             not null
#  quantity_prescribed  :integer
#  quantity_unit        :string
#  refills_allowed      :integer          default(0)
#  refills_remaining    :integer          default(0)
#  days_supply          :integer
#  indication           :string
#  status               :string           not null, default("active")
#  start_date           :date             not null
#  end_date             :date
#  prescribed_date      :datetime         not null
#  last_fill_date       :date
#  next_refill_date     :date
#  pharmacy_name        :string
#  pharmacy_phone       :string
#  prescriber_notes     :text
#  patient_instructions :text
#  side_effects         :text
#  contraindications    :text
#  interactions_checked :boolean          default(FALSE)
#  allergy_checked      :boolean          default(FALSE)
#  pregnancy_category   :string
#  controlled_substance :boolean          default(FALSE)
#  dea_schedule         :string
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  fhir_id              :string
#
# Indexes
#
#  index_medications_on_encounter_id       (encounter_id)
#  index_medications_on_fhir_id           (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_medications_on_medication_id     (medication_id) UNIQUE
#  index_medications_on_ndc_code          (ndc_code)
#  index_medications_on_patient_id        (patient_id)
#  index_medications_on_prescribed_by_id  (prescribed_by_id)
#  index_medications_on_rxnorm_code       (rxnorm_code)
#  index_medications_on_status            (status)
#
# Foreign Keys
#
#  fk_rails_... (encounter_id => encounters.id)
#  fk_rails_... (patient_id => patients.id)
#  fk_rails_... (prescribed_by_id => providers.id)
#

class Medication < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Constants
  DOSAGE_FORMS = %w[
    tablet capsule liquid injection cream ointment patch inhaler drops
    suppository spray gel lotion solution suspension powder
  ].freeze

  ROUTES = %w[
    oral intravenous intramuscular subcutaneous topical rectal vaginal
    nasal ophthalmic otic inhalation transdermal sublingual buccal
  ].freeze

  FREQUENCIES = %w[
    once_daily twice_daily three_times_daily four_times_daily
    every_4_hours every_6_hours every_8_hours every_12_hours
    as_needed weekly monthly once
  ].freeze

  STATUSES = %w[
    active completed stopped on_hold cancelled entered_in_error unknown
  ].freeze

  PREGNANCY_CATEGORIES = %w[A B C D X].freeze

  DEA_SCHEDULES = %w[CI CII CIII CIV CV].freeze

  # Associations
  belongs_to :patient
  belongs_to :prescribed_by, class_name: 'Provider'
  belongs_to :encounter, optional: true
  has_many :audit_logs, as: :auditable, dependent: :destroy
  has_many :medication_interactions, dependent: :destroy
  has_many :interacting_medications, through: :medication_interactions

  # Validations
  validates :medication_id, presence: true, uniqueness: true,
            format: { with: /\A[A-Z]{3}\d{8}\z/, message: 'must be format like MED12345678' }
  validates :medication_name, presence: true, length: { minimum: 2, maximum: 200 }
  validates :strength, presence: true, length: { minimum: 1, maximum: 50 }
  validates :dosage_form, presence: true, inclusion: { in: DOSAGE_FORMS }
  validates :route, presence: true, inclusion: { in: ROUTES }
  validates :frequency, presence: true, inclusion: { in: FREQUENCIES }
  validates :dosage_instructions, presence: true, length: { minimum: 5, maximum: 1000 }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :start_date, presence: true
  validates :prescribed_date, presence: true
  validates :quantity_prescribed, numericality: { greater_than: 0 }, allow_blank: true
  validates :refills_allowed, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 11 }
  validates :refills_remaining, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: :refills_allowed }
  validates :days_supply, numericality: { greater_than: 0, less_than_or_equal_to: 365 }, allow_blank: true
  validates :ndc_code, format: { with: /\A\d{4,5}-\d{3,4}-\d{1,2}\z/ }, allow_blank: true
  validates :rxnorm_code, numericality: { only_integer: true }, allow_blank: true
  validates :pregnancy_category, inclusion: { in: PREGNANCY_CATEGORIES }, allow_blank: true
  validates :dea_schedule, inclusion: { in: DEA_SCHEDULES }, if: :controlled_substance?
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Custom validations
  validate :end_date_after_start_date
  validate :prescriber_can_prescribe
  validate :controlled_substance_requirements
  validate :refill_logic_consistency
  validate :pharmacy_information_completeness

  # Scopes
  scope :active, -> { where(status: 'active') }
  scope :completed, -> { where(status: 'completed') }
  scope :stopped, -> { where(status: 'stopped') }
  scope :controlled, -> { where(controlled_substance: true) }
  scope :by_patient, ->(patient_id) { where(patient_id: patient_id) }
  scope :by_prescriber, ->(provider_id) { where(prescribed_by_id: provider_id) }
  scope :by_route, ->(route) { where(route: route) }
  scope :by_form, ->(form) { where(dosage_form: form) }
  scope :current, -> { where('start_date <= ? AND (end_date IS NULL OR end_date >= ?)', Date.current, Date.current) }
  scope :expired, -> { where('end_date < ?', Date.current) }
  scope :due_for_refill, -> { where('next_refill_date <= ?', Date.current).where('refills_remaining > 0') }
  scope :search_by_name, ->(query) {
    where(
      'medication_name ILIKE ? OR generic_name ILIKE ? OR brand_name ILIKE ?',
      "%#{query}%", "%#{query}%", "%#{query}%"
    )
  }

  # Callbacks
  before_create :generate_medication_id, if: -> { medication_id.blank? }
  before_save :calculate_next_refill_date
  before_save :set_controlled_substance_info
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?
  after_save :check_drug_interactions, if: :saved_change_to_status?
  after_save :check_drug_allergies, if: :saved_change_to_status?

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    search_by_name(query)
      .or(where(medication_id: query.upcase))
      .or(where(ndc_code: query))
      .or(where(rxnorm_code: query))
  end

  def self.generate_medication_id
    loop do
      id = "MED#{SecureRandom.random_number(99999999).to_s.rjust(8, '0')}"
      break id unless exists?(medication_id: id)
    end
  end

  def self.adherence_report(patient_id, days = 30)
    patient_medications = active.where(patient_id: patient_id)
    
    adherence_data = patient_medications.map do |med|
      {
        medication: med.display_name,
        prescribed_days: days,
        expected_refills: (days.to_f / med.days_supply.to_f).ceil,
        actual_refills: med.refill_history.count,
        adherence_percentage: med.calculate_adherence(days)
      }
    end
    
    adherence_data
  end

  # Instance methods
  def display_name
    parts = [medication_name, strength, dosage_form].compact
    parts.join(' ')
  end

  def full_medication_info
    info = [display_name]
    info << "Generic: #{generic_name}" if generic_name.present?
    info << "Brand: #{brand_name}" if brand_name.present?
    info.join(' | ')
  end

  def is_active?
    status == 'active' && !expired?
  end

  def expired?
    end_date.present? && end_date < Date.current
  end

  def current?
    start_date <= Date.current && (end_date.nil? || end_date >= Date.current)
  end

  def due_for_refill?
    return false unless is_active?
    return false if refills_remaining <= 0
    
    next_refill_date.present? && next_refill_date <= Date.current
  end

  def can_refill?
    is_active? && refills_remaining > 0
  end

  def days_until_refill
    return nil unless next_refill_date.present?
    
    (next_refill_date - Date.current).to_i
  end

  def days_remaining
    return nil unless end_date.present?
    
    (end_date - Date.current).to_i
  end

  def total_quantity_dispensed
    # This would integrate with pharmacy records
    # For now, calculate based on refills used
    refills_used = refills_allowed - refills_remaining
    (quantity_prescribed || 0) * (refills_used + 1)
  end

  def calculate_adherence(period_days = 30)
    return 0.0 unless days_supply.present?
    
    # Simplified adherence calculation
    # In practice, this would involve pharmacy fill data
    expected_days = period_days
    actual_days = [days_supply, period_days].min
    
    (actual_days.to_f / expected_days.to_f * 100).round(2)
  end

  def frequency_display
    frequency.humanize.gsub('_', ' ')
  end

  def dosage_summary
    "#{dosage_instructions} - #{frequency_display}"
  end

  def prescription_summary
    parts = [
      display_name,
      "Route: #{route.humanize}",
      "Frequency: #{frequency_display}",
      "Start: #{start_date.strftime('%B %d, %Y')}"
    ]
    
    parts << "End: #{end_date.strftime('%B %d, %Y')}" if end_date.present?
    parts << "Refills: #{refills_remaining}/#{refills_allowed}"
    
    parts.join(' | ')
  end

  def has_interactions?
    medication_interactions.exists?
  end

  def interaction_summary
    return 'No known interactions' unless has_interactions?
    
    interactions = medication_interactions.includes(:interacting_medication)
    interaction_names = interactions.map { |i| i.interacting_medication.medication_name }
    
    "Interactions with: #{interaction_names.join(', ')}"
  end

  def controlled_substance_info
    return 'Not controlled' unless controlled_substance?
    
    "Controlled Substance - Schedule #{dea_schedule}"
  end

  def to_fhir
    FhirMapperService.new(self).to_medication_resource
  end

  def stop_medication!(reason = nil, stop_date = Date.current)
    return false unless status.in?(%w[active on_hold])
    
    update!(
      status: 'stopped',
      end_date: stop_date
    )
    
    audit_logs.create!(
      action: 'stop',
      user: Current.user,
      details: {
        reason: reason,
        stop_date: stop_date,
        timestamp: Time.current
      }
    )
  end

  def refill_medication!
    return false unless can_refill?
    
    transaction do
      self.refills_remaining -= 1
      self.last_fill_date = Date.current
      save!
      
      audit_logs.create!(
        action: 'refill',
        user: Current.user,
        details: {
          refill_date: Date.current,
          refills_remaining: refills_remaining,
          timestamp: Time.current
        }
      )
    end
  end

  def hold_medication!(reason = nil)
    return false unless status == 'active'
    
    update!(status: 'on_hold')
    audit_logs.create!(
      action: 'hold',
      user: Current.user,
      details: {
        reason: reason,
        hold_date: Date.current,
        timestamp: Time.current
      }
    )
  end

  def resume_medication!
    return false unless status == 'on_hold'
    
    update!(status: 'active')
    audit_logs.create!(
      action: 'resume',
      user: Current.user,
      details: {
        resume_date: Date.current,
        timestamp: Time.current
      }
    )
  end

  private

  def generate_medication_id
    self.medication_id = self.class.generate_medication_id
  end

  def calculate_next_refill_date
    return unless last_fill_date.present? && days_supply.present?
    
    # Calculate when patient should run out of medication
    self.next_refill_date = last_fill_date + days_supply.days - 3.days # 3-day buffer
  end

  def set_controlled_substance_info
    # Simplified controlled substance detection
    controlled_keywords = %w[
      oxycodone hydrocodone morphine fentanyl adderall xanax 
      alprazolam lorazepam clonazepam
    ]
    
    if controlled_keywords.any? { |keyword| medication_name.downcase.include?(keyword) }
      self.controlled_substance = true
      # Set appropriate DEA schedule based on medication
      # This would normally come from a drug database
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

  def check_drug_interactions
    return unless status == 'active'
    
    # This would integrate with a drug interaction database
    # For now, we'll create a simple check
    ClinicalDecisionService.new(self).check_drug_interactions
  end

  def check_drug_allergies
    return unless status == 'active'
    
    # Check against patient's known allergies
    ClinicalDecisionService.new(self).check_drug_allergies
  end

  def end_date_after_start_date
    return unless start_date.present? && end_date.present?
    
    errors.add(:end_date, 'must be after start date') if end_date <= start_date
  end

  def prescriber_can_prescribe
    return unless prescribed_by.present?
    
    unless prescribed_by.can_prescribe?
      errors.add(:prescribed_by, 'does not have prescribing authority')
    end
  end

  def controlled_substance_requirements
    return unless controlled_substance?
    
    if dea_schedule.blank?
      errors.add(:dea_schedule, 'is required for controlled substances')
    end
    
    if prescribed_by.present? && prescribed_by.dea_number.blank?
      errors.add(:prescribed_by, 'must have DEA number to prescribe controlled substances')
    end
  end

  def refill_logic_consistency
    return unless refills_remaining.present? && refills_allowed.present?
    
    if refills_remaining > refills_allowed
      errors.add(:refills_remaining, 'cannot exceed refills allowed')
    end
  end

  def pharmacy_information_completeness
    has_pharmacy_name = pharmacy_name.present?
    has_pharmacy_phone = pharmacy_phone.present?
    
    if [has_pharmacy_name, has_pharmacy_phone].one?
      errors.add(:base, 'Pharmacy information must be complete (both name and phone) or empty')
    end
  end
end