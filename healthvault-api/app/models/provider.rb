# frozen_string_literal: true

# == Schema Information
#
# Table name: providers
#
#  id                 :bigint           not null, primary key
#  provider_id        :string           not null
#  first_name         :string           not null
#  middle_name        :string
#  last_name          :string           not null
#  title              :string
#  credentials        :string
#  specialties        :text
#  role               :string           not null
#  license_number     :string
#  license_state      :string
#  license_expiry     :date
#  npi_number         :string
#  dea_number         :string
#  email              :string           not null
#  phone              :string
#  department         :string
#  supervisor_id      :bigint
#  hire_date          :date
#  termination_date   :date
#  active             :boolean          default(TRUE)
#  can_prescribe      :boolean          default(FALSE)
#  accepts_new_patients :boolean        default(TRUE)
#  office_location    :string
#  office_hours       :jsonb
#  biography          :text
#  education          :text
#  languages_spoken   :text
#  created_at         :datetime         not null
#  updated_at         :datetime         not null
#  fhir_id            :string
#
# Indexes
#
#  index_providers_on_email        (email) UNIQUE
#  index_providers_on_fhir_id      (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_providers_on_npi_number   (npi_number) UNIQUE WHERE (npi_number IS NOT NULL)
#  index_providers_on_provider_id  (provider_id) UNIQUE
#  index_providers_on_supervisor_id (supervisor_id)
#
# Foreign Keys
#
#  fk_rails_... (supervisor_id => providers.id)
#

class Provider < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Associations
  belongs_to :supervisor, class_name: 'Provider', optional: true
  has_many :supervised_providers, class_name: 'Provider', foreign_key: 'supervisor_id', dependent: :nullify
  has_many :patient_assignments, class_name: 'Patient', foreign_key: 'preferred_provider_id', dependent: :nullify
  has_many :encounters, dependent: :restrict_with_error
  has_many :observations, dependent: :restrict_with_error
  has_many :appointments, dependent: :restrict_with_error
  has_many :prescriptions, class_name: 'Medication', foreign_key: 'prescribed_by_id', dependent: :restrict_with_error
  has_many :audit_logs, as: :auditable, dependent: :destroy

  # Validations
  validates :provider_id, presence: true, uniqueness: true,
            format: { with: /\A[A-Z]{2,3}\d{4,6}\z/, message: 'must be format like DR001234 or RN001234' }
  validates :first_name, presence: true, length: { minimum: 1, maximum: 50 }
  validates :last_name, presence: true, length: { minimum: 1, maximum: 50 }
  validates :middle_name, length: { maximum: 50 }, allow_blank: true
  validates :title, inclusion: { 
    in: %w[Dr. Mr. Mrs. Ms. Prof. Rev.] 
  }, allow_blank: true
  validates :credentials, length: { maximum: 100 }, allow_blank: true
  validates :role, presence: true, inclusion: { 
    in: %w[physician nurse_practitioner physician_assistant nurse pharmacist therapist administrator technician] 
  }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }, 
            uniqueness: { case_sensitive: false }
  validates :phone, format: { with: /\A\+?[\d\s\-\(\)\.]+\z/ }, 
            length: { minimum: 10, maximum: 20 }, allow_blank: true
  validates :license_number, presence: true, if: :requires_license?
  validates :license_state, presence: true, if: :requires_license?
  validates :license_expiry, presence: true, if: :requires_license?
  validates :npi_number, format: { with: /\A\d{10}\z/ }, uniqueness: true, allow_blank: true
  validates :dea_number, format: { with: /\A[A-Z]{2}\d{7}\z/ }, allow_blank: true
  validates :department, inclusion: { 
    in: %w[emergency_medicine family_medicine internal_medicine pediatrics cardiology neurology orthopedics 
           radiology pathology anesthesiology surgery pharmacy nursing administration] 
  }, allow_blank: true
  validates :hire_date, presence: true
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Custom validations
  validate :license_expiry_not_past, if: :license_expiry?
  validate :termination_after_hire_date
  validate :supervisor_hierarchy_validity
  validate :prescribing_authority_requirements

  # Scopes
  scope :active, -> { where(active: true, termination_date: nil) }
  scope :inactive, -> { where.not(termination_date: nil) }
  scope :physicians, -> { where(role: 'physician') }
  scope :nurses, -> { where(role: %w[nurse nurse_practitioner]) }
  scope :can_prescribe, -> { where(can_prescribe: true) }
  scope :accepting_patients, -> { where(accepts_new_patients: true) }
  scope :by_department, ->(dept) { where(department: dept) }
  scope :by_specialty, ->(specialty) { where('specialties LIKE ?', "%#{specialty}%") }
  scope :search_by_name, ->(query) {
    where(
      'LOWER(first_name) LIKE ? OR LOWER(last_name) LIKE ? OR LOWER(middle_name) LIKE ?',
      "%#{query.downcase}%", "%#{query.downcase}%", "%#{query.downcase}%"
    )
  }

  # Callbacks
  before_create :generate_provider_id, if: -> { provider_id.blank? }
  before_save :normalize_phone_number
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?

  # JSON attributes
  attribute :office_hours, :json, default: -> {
    {
      monday: { open: '08:00', close: '17:00', closed: false },
      tuesday: { open: '08:00', close: '17:00', closed: false },
      wednesday: { open: '08:00', close: '17:00', closed: false },
      thursday: { open: '08:00', close: '17:00', closed: false },
      friday: { open: '08:00', close: '17:00', closed: false },
      saturday: { closed: true },
      sunday: { closed: true }
    }
  }

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    search_by_name(query)
      .or(where(provider_id: query.upcase))
      .or(where(email: query.downcase))
      .or(where(npi_number: query))
      .or(where('credentials LIKE ?', "%#{query}%"))
  end

  def self.available_for_appointments(date = Date.current)
    active
      .accepting_patients
      .where.not(id: Appointment.on_date(date).select(:provider_id))
  end

  def self.generate_provider_id(role)
    prefix = case role
             when 'physician' then 'DR'
             when 'nurse_practitioner' then 'NP'
             when 'physician_assistant' then 'PA'
             when 'nurse' then 'RN'
             when 'pharmacist' then 'PH'
             else 'PR'
             end
    
    loop do
      id = "#{prefix}#{SecureRandom.random_number(999999).to_s.rjust(6, '0')}"
      break id unless exists?(provider_id: id)
    end
  end

  # Instance methods
  def full_name
    name_parts = [title, first_name, middle_name, last_name, credentials].compact
    name_parts.join(' ')
  end

  def display_name
    "#{first_name} #{last_name}, #{credentials}"
  end

  def specialty_list
    return [] if specialties.blank?
    
    specialties.split(',').map(&:strip).reject(&:empty?)
  end

  def languages_list
    return [] if languages_spoken.blank?
    
    languages_spoken.split(',').map(&:strip).reject(&:empty?)
  end

  def is_active?
    active && termination_date.nil?
  end

  def license_valid?
    return false unless license_expiry.present?
    
    license_expiry >= Date.current
  end

  def can_see_patient?(patient)
    return true if role.in?(%w[physician nurse_practitioner])
    return true if patient.preferred_provider_id == id
    return true if supervised_providers.exists?(id: patient.preferred_provider_id)
    
    false
  end

  def upcoming_appointments(days = 7)
    appointments.where(
      scheduled_at: Time.current..(Time.current + days.days),
      status: %w[scheduled confirmed]
    ).order(:scheduled_at)
  end

  def patient_load
    patient_assignments.active.count
  end

  def available_on?(date, time = nil)
    return false unless is_active?
    
    day_name = date.strftime('%A').downcase
    day_hours = office_hours[day_name] || office_hours[day_name.to_sym]
    
    return false if day_hours.nil? || day_hours['closed']
    
    return true if time.nil?
    
    open_time = Time.parse(day_hours['open'])
    close_time = Time.parse(day_hours['close'])
    
    time.between?(open_time, close_time)
  end

  def years_of_experience
    return 0 unless hire_date.present?
    
    ((Date.current - hire_date) / 365.25).floor
  end

  def to_fhir
    FhirMapperService.new(self).to_practitioner_resource
  end

  def deactivate!(reason = nil)
    update!(active: false, termination_date: Date.current)
    audit_logs.create!(
      action: 'deactivate',
      user: Current.user,
      details: { reason: reason, timestamp: Time.current }
    )
  end

  def reactivate!
    update!(active: true, termination_date: nil)
    audit_logs.create!(
      action: 'reactivate',
      user: Current.user,
      details: { timestamp: Time.current }
    )
  end

  private

  def generate_provider_id
    self.provider_id = self.class.generate_provider_id(role)
  end

  def normalize_phone_number
    return unless phone_changed? && phone.present?
    
    digits = phone.gsub(/\D/, '')
    self.phone = if digits.length == 10
                   "#{digits[0..2]}-#{digits[3..5]}-#{digits[6..9]}"
                 else
                   phone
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

  def requires_license?
    role.in?(%w[physician nurse_practitioner physician_assistant nurse pharmacist])
  end

  def license_expiry_not_past
    return unless license_expiry.present?
    
    if license_expiry < Date.current
      errors.add(:license_expiry, 'cannot be in the past')
    elsif license_expiry < 30.days.from_now.to_date
      errors.add(:license_expiry, 'expires within 30 days - please renew')
    end
  end

  def termination_after_hire_date
    return unless hire_date.present? && termination_date.present?
    
    errors.add(:termination_date, 'must be after hire date') if termination_date < hire_date
  end

  def supervisor_hierarchy_validity
    return unless supervisor_id.present?
    
    errors.add(:supervisor, 'cannot supervise themselves') if supervisor_id == id
    
    if supervisor.present?
      current_supervisor = supervisor
      hierarchy_chain = [id]
      
      while current_supervisor.present?
        if hierarchy_chain.include?(current_supervisor.id)
          errors.add(:supervisor, 'creates circular reference in hierarchy')
          break
        end
        
        hierarchy_chain << current_supervisor.id
        current_supervisor = current_supervisor.supervisor
      end
    end
  end

  def prescribing_authority_requirements
    return unless can_prescribe
    
    unless role.in?(%w[physician nurse_practitioner physician_assistant])
      errors.add(:can_prescribe, 'is not allowed for this role')
    end
    
    if dea_number.blank?
      errors.add(:dea_number, 'is required for prescribing authority')
    end
  end
end