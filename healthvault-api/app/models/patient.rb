# frozen_string_literal: true

# == Schema Information
#
# Table name: patients
#
#  id                    :bigint           not null, primary key
#  medical_record_number :string           not null
#  first_name           :string           not null
#  middle_name          :string
#  last_name            :string           not null
#  date_of_birth        :date             not null
#  gender               :string           not null
#  ssn                  :string
#  phone_primary        :string
#  phone_secondary      :string
#  email                :string
#  address_line1        :string
#  address_line2        :string
#  city                 :string
#  state                :string
#  zip_code             :string
#  country              :string           default("US")
#  emergency_contact_name :string
#  emergency_contact_phone :string
#  emergency_contact_relationship :string
#  insurance_provider   :string
#  insurance_policy_number :string
#  insurance_group_number :string
#  primary_language     :string           default("en")
#  marital_status       :string
#  occupation           :string
#  race                 :string
#  ethnicity            :string
#  religion             :string
#  allergies            :text
#  medical_history      :text
#  current_medications  :text
#  preferred_provider_id :bigint
#  active               :boolean          default(TRUE)
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  fhir_id              :string
#
# Indexes
#
#  index_patients_on_email                   (email) UNIQUE WHERE (email IS NOT NULL)
#  index_patients_on_fhir_id                (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_patients_on_medical_record_number  (medical_record_number) UNIQUE
#  index_patients_on_preferred_provider_id  (preferred_provider_id)
#  index_patients_on_ssn                    (ssn) UNIQUE WHERE (ssn IS NOT NULL)
#
# Foreign Keys
#
#  fk_rails_... (preferred_provider_id => providers.id)
#

class Patient < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Associations
  belongs_to :preferred_provider, class_name: 'Provider', optional: true
  has_many :encounters, dependent: :restrict_with_error
  has_many :observations, dependent: :restrict_with_error
  has_many :medications, dependent: :restrict_with_error
  has_many :appointments, dependent: :restrict_with_error
  has_many :audit_logs, as: :auditable, dependent: :destroy
  has_many_attached :documents

  # Validations
  validates :medical_record_number, presence: true, uniqueness: true, 
            format: { with: /\A[A-Z0-9]{6,12}\z/, message: 'must be 6-12 alphanumeric characters' }
  validates :first_name, presence: true, length: { minimum: 1, maximum: 50 }
  validates :last_name, presence: true, length: { minimum: 1, maximum: 50 }
  validates :middle_name, length: { maximum: 50 }, allow_blank: true
  validates :date_of_birth, presence: true
  validates :gender, presence: true, inclusion: { in: %w[male female other unknown] }
  validates :email, format: { with: URI::MailTo::EMAIL_REGEXP }, uniqueness: { case_sensitive: false }, allow_blank: true
  validates :phone_primary, format: { with: /\A\+?[\d\s\-\(\)\.]+\z/ }, length: { minimum: 10, maximum: 20 }, allow_blank: true
  validates :phone_secondary, format: { with: /\A\+?[\d\s\-\(\)\.]+\z/ }, length: { minimum: 10, maximum: 20 }, allow_blank: true
  validates :ssn, format: { with: /\A\d{3}-\d{2}-\d{4}\z/ }, uniqueness: true, allow_blank: true
  validates :zip_code, format: { with: /\A\d{5}(-\d{4})?\z/ }, allow_blank: true
  validates :primary_language, inclusion: { in: %w[en es fr de it pt zh ja ko ar] }
  validates :marital_status, inclusion: { in: %w[single married divorced widowed separated] }, allow_blank: true
  validates :race, inclusion: { 
    in: %w[american_indian_alaska_native asian black_african_american native_hawaiian_pacific_islander white other] 
  }, allow_blank: true
  validates :ethnicity, inclusion: { in: %w[hispanic_latino not_hispanic_latino] }, allow_blank: true
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Custom validations
  validate :date_of_birth_not_in_future
  validate :age_appropriate_for_services
  validate :emergency_contact_completeness

  # Scopes
  scope :active, -> { where(active: true) }
  scope :inactive, -> { where(active: false) }
  scope :by_provider, ->(provider_id) { where(preferred_provider_id: provider_id) }
  scope :by_age_range, ->(min_age, max_age) { 
    where(date_of_birth: (Date.current - max_age.years)..(Date.current - min_age.years))
  }
  scope :by_gender, ->(gender) { where(gender: gender) }
  scope :search_by_name, ->(query) {
    where(
      'LOWER(first_name) LIKE ? OR LOWER(last_name) LIKE ? OR LOWER(middle_name) LIKE ?',
      "%#{query.downcase}%", "%#{query.downcase}%", "%#{query.downcase}%"
    )
  }

  # Callbacks
  before_create :generate_medical_record_number, if: -> { medical_record_number.blank? }
  before_save :normalize_phone_numbers
  before_save :encrypt_sensitive_data
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    search_by_name(query)
      .or(where(medical_record_number: query.upcase))
      .or(where(email: query.downcase))
      .or(where('phone_primary LIKE ?', "%#{query.gsub(/\D/, '')}%"))
  end

  def self.generate_mrn
    loop do
      mrn = "MRN#{SecureRandom.alphanumeric(6).upcase}"
      break mrn unless exists?(medical_record_number: mrn)
    end
  end

  # Instance methods
  def full_name
    [first_name, middle_name, last_name].compact.join(' ')
  end

  def age
    return nil unless date_of_birth
    
    today = Date.current
    age = today.year - date_of_birth.year
    age -= 1 if today < date_of_birth + age.years
    age
  end

  def age_at_date(date)
    return nil unless date_of_birth && date
    
    age = date.year - date_of_birth.year
    age -= 1 if date < date_of_birth + age.years
    age
  end

  def primary_address
    return nil unless address_line1.present?
    
    address_parts = [address_line1, address_line2, city, state, zip_code].compact
    address_parts.join(', ')
  end

  def formatted_phone_primary
    return nil unless phone_primary.present?
    
    digits = phone_primary.gsub(/\D/, '')
    return phone_primary if digits.length != 10
    
    "(#{digits[0..2]}) #{digits[3..5]}-#{digits[6..9]}"
  end

  def masked_ssn
    return nil unless ssn.present?
    
    "XXX-XX-#{ssn.last(4)}"
  end

  def has_complete_contact_info?
    email.present? || phone_primary.present?
  end

  def has_insurance?
    insurance_provider.present? && insurance_policy_number.present?
  end

  def recent_encounters(limit = 5)
    encounters.order(created_at: :desc).limit(limit)
  end

  def active_medications
    medications.where(status: 'active')
  end

  def known_allergies
    return [] if allergies.blank?
    
    allergies.split(',').map(&:strip).reject(&:empty?)
  end

  def to_fhir
    FhirMapperService.new(self).to_patient_resource
  end

  def deactivate!
    update!(active: false)
    audit_logs.create!(
      action: 'deactivate',
      user: Current.user,
      details: { reason: 'Patient deactivated', timestamp: Time.current }
    )
  end

  def reactivate!
    update!(active: true)
    audit_logs.create!(
      action: 'reactivate', 
      user: Current.user,
      details: { reason: 'Patient reactivated', timestamp: Time.current }
    )
  end

  private

  def generate_medical_record_number
    self.medical_record_number = self.class.generate_mrn
  end

  def normalize_phone_numbers
    self.phone_primary = normalize_phone(phone_primary) if phone_primary_changed?
    self.phone_secondary = normalize_phone(phone_secondary) if phone_secondary_changed?
  end

  def normalize_phone(phone)
    return nil if phone.blank?
    
    digits = phone.gsub(/\D/, '')
    return phone if digits.length != 10
    
    "#{digits[0..2]}-#{digits[3..5]}-#{digits[6..9]}"
  end

  def encrypt_sensitive_data
    # In a real application, you would encrypt SSN and other sensitive data
    # This is a placeholder for encryption logic
    self.ssn = ssn.upcase if ssn_changed? && ssn.present?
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

  def date_of_birth_not_in_future
    return unless date_of_birth.present?
    
    errors.add(:date_of_birth, 'cannot be in the future') if date_of_birth > Date.current
  end

  def age_appropriate_for_services
    return unless date_of_birth.present?
    
    current_age = age
    errors.add(:date_of_birth, 'patient must be at least 0 years old') if current_age < 0
    errors.add(:date_of_birth, 'patient age exceeds maximum (150 years)') if current_age > 150
  end

  def emergency_contact_completeness
    has_name = emergency_contact_name.present?
    has_phone = emergency_contact_phone.present?
    has_relationship = emergency_contact_relationship.present?
    
    if [has_name, has_phone, has_relationship].any? && ![has_name, has_phone, has_relationship].all?
      errors.add(:base, 'Emergency contact information must be complete (name, phone, and relationship)')
    end
  end
end