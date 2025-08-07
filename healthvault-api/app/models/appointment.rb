# frozen_string_literal: true

# == Schema Information
#
# Table name: appointments
#
#  id                   :bigint           not null, primary key
#  appointment_id       :string           not null
#  patient_id           :bigint           not null
#  provider_id          :bigint           not null
#  encounter_id         :bigint
#  appointment_type     :string           not null
#  status               :string           not null, default("scheduled")
#  priority             :string           default("routine")
#  scheduled_at         :datetime         not null
#  duration_minutes     :integer          not null, default(30)
#  end_time             :datetime
#  location             :string           not null
#  room_number          :string
#  reason               :text             not null
#  notes                :text
#  patient_instructions :text
#  preparation_required :text
#  confirmation_sent    :boolean          default(FALSE)
#  reminder_sent        :boolean          default(FALSE)
#  no_show              :boolean          default(FALSE)
#  cancelled_at         :datetime
#  cancellation_reason  :text
#  rescheduled_from_id  :bigint
#  telehealth           :boolean          default(FALSE)
#  meeting_url          :string
#  check_in_time        :datetime
#  check_out_time       :datetime
#  wait_time_minutes    :integer
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  fhir_id              :string
#
# Indexes
#
#  index_appointments_on_appointment_id        (appointment_id) UNIQUE
#  index_appointments_on_fhir_id              (fhir_id) UNIQUE WHERE (fhir_id IS NOT NULL)
#  index_appointments_on_patient_id           (patient_id)
#  index_appointments_on_provider_id          (provider_id)
#  index_appointments_on_rescheduled_from_id  (rescheduled_from_id)
#  index_appointments_on_scheduled_at         (scheduled_at)
#  index_appointments_on_status               (status)
#
# Foreign Keys
#
#  fk_rails_... (encounter_id => encounters.id)
#  fk_rails_... (patient_id => patients.id)
#  fk_rails_... (provider_id => providers.id)
#  fk_rails_... (rescheduled_from_id => appointments.id)
#

class Appointment < ApplicationRecord
  include FhirMappable
  include Auditable
  include Searchable

  # Constants
  APPOINTMENT_TYPES = %w[
    consultation follow_up new_patient annual_physical emergency
    preventive_care procedure lab_work imaging telehealth urgent
    vaccination therapy routine_visit
  ].freeze

  STATUSES = %w[
    scheduled confirmed arrived in_progress completed cancelled
    no_show rescheduled entered_in_error
  ].freeze

  PRIORITIES = %w[
    routine urgent asap stat
  ].freeze

  # Associations
  belongs_to :patient
  belongs_to :provider
  belongs_to :encounter, optional: true
  belongs_to :rescheduled_from, class_name: 'Appointment', optional: true
  has_many :rescheduled_appointments, class_name: 'Appointment', 
           foreign_key: 'rescheduled_from_id', dependent: :nullify
  has_many :audit_logs, as: :auditable, dependent: :destroy

  # Validations
  validates :appointment_id, presence: true, uniqueness: true,
            format: { with: /\A[A-Z]{3}\d{8}\z/, message: 'must be format like APT12345678' }
  validates :appointment_type, presence: true, inclusion: { in: APPOINTMENT_TYPES }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :priority, inclusion: { in: PRIORITIES }
  validates :scheduled_at, presence: true
  validates :duration_minutes, presence: true, numericality: { 
    greater_than: 0, less_than_or_equal_to: 480 
  }
  validates :location, presence: true, length: { minimum: 2, maximum: 100 }
  validates :reason, presence: true, length: { minimum: 5, maximum: 1000 }
  validates :meeting_url, presence: true, if: :telehealth?
  validates :meeting_url, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]) }, 
            if: -> { telehealth? && meeting_url.present? }
  validates :fhir_id, uniqueness: true, allow_blank: true

  # Custom validations
  validate :scheduled_in_future, on: :create
  validate :provider_available_at_time
  validate :patient_not_double_booked
  validate :business_hours_scheduling
  validate :cancellation_reason_present, if: -> { status == 'cancelled' }
  validate :telehealth_requirements

  # Scopes
  scope :active, -> { where.not(status: %w[cancelled entered_in_error]) }
  scope :today, -> { where(scheduled_at: Date.current.beginning_of_day..Date.current.end_of_day) }
  scope :this_week, -> { where(scheduled_at: Date.current.beginning_of_week..Date.current.end_of_week) }
  scope :upcoming, -> { where('scheduled_at > ?', Time.current) }
  scope :past, -> { where('scheduled_at < ?', Time.current) }
  scope :by_status, ->(status) { where(status: status) }
  scope :by_type, ->(type) { where(appointment_type: type) }
  scope :by_patient, ->(patient_id) { where(patient_id: patient_id) }
  scope :by_provider, ->(provider_id) { where(provider_id: provider_id) }
  scope :on_date, ->(date) { where(scheduled_at: date.beginning_of_day..date.end_of_day) }
  scope :confirmed, -> { where(status: 'confirmed') }
  scope :requiring_reminder, -> { where(reminder_sent: false, status: %w[scheduled confirmed]) }
  scope :no_shows, -> { where(no_show: true) }
  scope :telehealth, -> { where(telehealth: true) }

  # Callbacks
  before_create :generate_appointment_id, if: -> { appointment_id.blank? }
  before_save :calculate_end_time
  before_save :generate_meeting_url, if: -> { telehealth? && meeting_url.blank? }
  after_create :create_audit_log
  after_update :create_audit_log, if: :saved_changes?
  after_save :send_confirmation, if: :saved_change_to_status?
  after_save :update_encounter_status, if: :saved_change_to_status?

  # Class methods
  def self.search(query)
    return none if query.blank?
    
    joins(:patient)
      .where(
        'appointments.appointment_id LIKE ? OR appointments.reason ILIKE ? OR 
         patients.first_name ILIKE ? OR patients.last_name ILIKE ?',
        "%#{query}%", "%#{query}%", "%#{query}%", "%#{query}%"
      )
  end

  def self.generate_appointment_id
    loop do
      id = "APT#{SecureRandom.random_number(99999999).to_s.rjust(8, '0')}"
      break id unless exists?(appointment_id: id)
    end
  end

  def self.available_slots(provider_id, date, duration_minutes = 30)
    provider = Provider.find(provider_id)
    return [] unless provider.available_on?(date)
    
    existing_appointments = where(
      provider_id: provider_id, 
      scheduled_at: date.beginning_of_day..date.end_of_day
    ).active.order(:scheduled_at)
    
    # Generate available slots based on provider's office hours
    # This is a simplified implementation
    office_hours = provider.office_hours[date.strftime('%A').downcase] || {}
    return [] if office_hours['closed']
    
    start_time = Time.parse(office_hours['open'])
    end_time = Time.parse(office_hours['close'])
    slot_duration = duration_minutes.minutes
    
    available_slots = []
    current_time = start_time
    
    while current_time + slot_duration <= end_time
      slot_end = current_time + slot_duration
      
      # Check if slot conflicts with existing appointment
      conflict = existing_appointments.any? do |apt|
        apt_start = apt.scheduled_at.strftime('%H:%M')
        apt_end = apt.end_time.strftime('%H:%M')
        
        current_time.strftime('%H:%M') < apt_end && 
        slot_end.strftime('%H:%M') > apt_start
      end
      
      available_slots << current_time.strftime('%H:%M') unless conflict
      current_time += 15.minutes # 15-minute intervals
    end
    
    available_slots
  end

  def self.no_show_rate(provider_id = nil, date_range = 30.days)
    appointments = provider_id ? by_provider(provider_id) : all
    total = appointments.where(
      'scheduled_at >= ? AND scheduled_at <= ?', 
      date_range.ago, Time.current
    ).count
    
    return 0.0 if total.zero?
    
    no_shows = appointments.where(no_show: true).count
    (no_shows.to_f / total.to_f * 100).round(2)
  end

  # Instance methods
  def appointment_summary
    "#{appointment_type.humanize} with #{provider.display_name} on #{scheduled_at.strftime('%B %d, %Y at %I:%M %p')}"
  end

  def is_upcoming?
    scheduled_at > Time.current
  end

  def is_today?
    scheduled_at.to_date == Date.current
  end

  def is_overdue?
    scheduled_at < Time.current && status.in?(%w[scheduled confirmed])
  end

  def duration_formatted
    hours = duration_minutes / 60
    minutes = duration_minutes % 60
    
    if hours > 0
      "#{hours}h #{minutes}m"
    else
      "#{minutes}m"
    end
  end

  def time_until_appointment
    return nil if scheduled_at <= Time.current
    
    distance = ((scheduled_at - Time.current) / 1.hour).round(1)
    
    if distance < 24
      "#{distance} hours"
    else
      days = (distance / 24).round(1)
      "#{days} days"
    end
  end

  def can_be_cancelled?
    status.in?(%w[scheduled confirmed]) && scheduled_at > 24.hours.from_now
  end

  def can_be_rescheduled?
    status.in?(%w[scheduled confirmed cancelled]) && scheduled_at > 2.hours.from_now
  end

  def requires_preparation?
    preparation_required.present?
  end

  def wait_time_formatted
    return 'N/A' unless wait_time_minutes.present?
    
    hours = wait_time_minutes / 60
    minutes = wait_time_minutes % 60
    
    if hours > 0
      "#{hours}h #{minutes}m"
    else
      "#{minutes}m"
    end
  end

  def check_in!
    return false unless status.in?(%w[confirmed scheduled])
    
    update!(
      status: 'arrived',
      check_in_time: Time.current
    )
    
    audit_logs.create!(
      action: 'check_in',
      user: Current.user,
      details: {
        check_in_time: Time.current,
        timestamp: Time.current
      }
    )
  end

  def start_appointment!
    return false unless status == 'arrived'
    
    # Calculate wait time
    wait_time = check_in_time.present? ? 
                ((Time.current - check_in_time) / 1.minute).round : 0
    
    update!(
      status: 'in_progress',
      wait_time_minutes: wait_time
    )
    
    # Create encounter if it doesn't exist
    create_encounter_from_appointment! unless encounter.present?
  end

  def complete_appointment!
    return false unless status == 'in_progress'
    
    update!(
      status: 'completed',
      check_out_time: Time.current
    )
    
    # Update associated encounter
    encounter&.update!(status: 'finished', end_time: Time.current)
  end

  def cancel_appointment!(reason = nil, cancelled_by = nil)
    return false unless can_be_cancelled?
    
    update!(
      status: 'cancelled',
      cancelled_at: Time.current,
      cancellation_reason: reason
    )
    
    audit_logs.create!(
      action: 'cancel',
      user: cancelled_by || Current.user,
      details: {
        reason: reason,
        cancelled_at: Time.current,
        timestamp: Time.current
      }
    )
  end

  def reschedule_appointment!(new_datetime, reason = nil)
    return false unless can_be_rescheduled?
    
    transaction do
      # Create new appointment
      new_appointment = dup
      new_appointment.assign_attributes(
        appointment_id: nil,
        scheduled_at: new_datetime,
        status: 'scheduled',
        rescheduled_from_id: id,
        created_at: Time.current,
        updated_at: Time.current
      )
      
      new_appointment.save!
      
      # Update current appointment
      update!(
        status: 'rescheduled',
        cancelled_at: Time.current,
        cancellation_reason: "Rescheduled to #{new_datetime.strftime('%B %d, %Y at %I:%M %p')}"
      )
      
      audit_logs.create!(
        action: 'reschedule',
        user: Current.user,
        details: {
          original_time: scheduled_at,
          new_time: new_datetime,
          reason: reason,
          new_appointment_id: new_appointment.id,
          timestamp: Time.current
        }
      )
      
      new_appointment
    end
  end

  def mark_no_show!
    return false unless is_overdue?
    
    update!(
      status: 'no_show',
      no_show: true
    )
    
    audit_logs.create!(
      action: 'no_show',
      user: Current.user,
      details: {
        scheduled_time: scheduled_at,
        timestamp: Time.current
      }
    )
  end

  def confirm_appointment!
    return false unless status == 'scheduled'
    
    update!(
      status: 'confirmed',
      confirmation_sent: true
    )
  end

  def send_reminder!
    return false if reminder_sent?
    
    # This would integrate with your notification system
    # For now, just mark as sent
    update!(reminder_sent: true)
  end

  def to_fhir
    FhirMapperService.new(self).to_appointment_resource
  end

  def create_encounter_from_appointment!
    return if encounter.present?
    
    self.encounter = Encounter.create!(
      patient: patient,
      provider: provider,
      encounter_type: map_appointment_type_to_encounter_type,
      status: 'arrived',
      start_time: Time.current,
      location: location,
      department: provider.department || 'General',
      reason_for_visit: reason,
      chief_complaint: reason
    )
    
    save!
  end

  private

  def generate_appointment_id
    self.appointment_id = self.class.generate_appointment_id
  end

  def calculate_end_time
    return unless scheduled_at.present? && duration_minutes.present?
    
    self.end_time = scheduled_at + duration_minutes.minutes
  end

  def generate_meeting_url
    return unless telehealth?
    
    # This would integrate with your telehealth platform
    # For now, generate a placeholder URL
    self.meeting_url = "https://healthvault-telehealth.com/meeting/#{appointment_id}"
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

  def send_confirmation
    return unless status == 'confirmed'
    
    # This would integrate with your notification system
    # For now, just log the action
    Rails.logger.info "Sending confirmation for appointment #{appointment_id}"
  end

  def update_encounter_status
    return unless encounter.present?
    
    case status
    when 'arrived'
      encounter.update!(status: 'arrived')
    when 'in_progress'
      encounter.update!(status: 'in_progress')
    when 'completed'
      encounter.update!(status: 'finished')
    when 'cancelled'
      encounter.update!(status: 'cancelled')
    end
  end

  def scheduled_in_future
    return unless scheduled_at.present?
    
    errors.add(:scheduled_at, 'must be in the future') if scheduled_at <= Time.current
  end

  def provider_available_at_time
    return unless provider.present? && scheduled_at.present?
    
    unless provider.available_on?(scheduled_at.to_date, scheduled_at)
      errors.add(:scheduled_at, 'provider is not available at this time')
    end
  end

  def patient_not_double_booked
    return unless patient_id.present? && scheduled_at.present? && end_time.present?
    
    conflicting = Appointment.where(patient_id: patient_id)
                             .active
                             .where.not(id: id)
                             .where(
                               '(scheduled_at < ? AND end_time > ?) OR (scheduled_at < ? AND end_time > ?)',
                               end_time, scheduled_at, scheduled_at, end_time
                             )
    
    errors.add(:scheduled_at, 'conflicts with another appointment') if conflicting.exists?
  end

  def business_hours_scheduling
    return unless scheduled_at.present?
    
    # Only allow scheduling during business hours (simplified check)
    hour = scheduled_at.hour
    day = scheduled_at.wday
    
    # Monday-Friday 8 AM to 6 PM, Saturday 9 AM to 1 PM
    business_hours = case day
                     when 1..5  # Monday-Friday
                       (8..17)
                     when 6     # Saturday
                       (9..12)
                     else
                       nil
                     end
    
    if business_hours.nil?
      errors.add(:scheduled_at, 'appointments not available on Sundays')
    elsif !business_hours.include?(hour)
      errors.add(:scheduled_at, 'must be during business hours')
    end
  end

  def cancellation_reason_present
    return unless status == 'cancelled'
    
    errors.add(:cancellation_reason, 'is required when cancelling') if cancellation_reason.blank?
  end

  def telehealth_requirements
    return unless telehealth?
    
    errors.add(:meeting_url, 'is required for telehealth appointments') if meeting_url.blank?
  end

  def map_appointment_type_to_encounter_type
    case appointment_type
    when 'consultation'
      'consultation'
    when 'follow_up'
      'follow_up'
    when 'emergency'
      'emergency'
    when 'telehealth'
      'telehealth'
    when 'preventive_care', 'annual_physical'
      'preventive'
    else
      'ambulatory'
    end
  end
end