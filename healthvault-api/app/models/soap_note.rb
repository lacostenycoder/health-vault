# frozen_string_literal: true

# == Schema Information
#
# Table name: soap_notes
#
#  id               :bigint           not null, primary key
#  encounter_id     :bigint           not null
#  provider_id      :bigint           not null
#  subjective       :text
#  objective        :text
#  assessment       :text
#  plan             :text
#  additional_notes :text
#  finalized        :boolean          default(FALSE)
#  finalized_at     :datetime
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_soap_notes_on_encounter_id                  (encounter_id)
#  index_soap_notes_on_encounter_id_and_provider_id  (encounter_id,provider_id) UNIQUE
#  index_soap_notes_on_finalized                     (finalized)
#  index_soap_notes_on_finalized_at                  (finalized_at)
#  index_soap_notes_on_provider_id                   (provider_id)
#
# Foreign Keys
#
#  fk_rails_... (encounter_id => encounters.id)
#  fk_rails_... (provider_id => providers.id)
#

class SoapNote < ApplicationRecord
  include Auditable

  # Associations
  belongs_to :encounter
  belongs_to :provider

  # Validations
  validates :encounter_id, uniqueness: { 
    scope: :provider_id,
    message: 'SOAP note already exists for this encounter and provider'
  }

  # Custom validations
  validate :cannot_edit_finalized_note, if: :finalized?
  validate :finalization_requirements, if: :finalized?

  # Scopes
  scope :finalized, -> { where(finalized: true) }
  scope :draft, -> { where(finalized: false) }
  scope :by_provider, ->(provider_id) { where(provider_id: provider_id) }
  scope :recent, ->(days = 30) { where('created_at >= ?', days.days.ago) }

  # Callbacks
  before_update :set_finalized_at, if: -> { finalized_changed? && finalized? }
  after_update :update_encounter_status, if: :saved_change_to_finalized?

  # Instance methods
  def is_complete?
    [subjective, objective, assessment, plan].all?(&:present?)
  end

  def completion_percentage
    sections = [subjective, objective, assessment, plan]
    completed_sections = sections.count(&:present?)
    (completed_sections.to_f / sections.length * 100).round
  end

  def can_be_edited?
    !finalized?
  end

  def finalize!
    return false unless is_complete?
    return false if finalized?

    update!(
      finalized: true,
      finalized_at: Time.current
    )
  end

  def soap_summary
    sections = []
    sections << "S: #{subjective&.truncate(100)}" if subjective.present?
    sections << "O: #{objective&.truncate(100)}" if objective.present?
    sections << "A: #{assessment&.truncate(100)}" if assessment.present?
    sections << "P: #{plan&.truncate(100)}" if plan.present?
    
    sections.join("\n")
  end

  def word_count
    text_content = [subjective, objective, assessment, plan, additional_notes].compact.join(' ')
    text_content.split.length
  end

  def estimated_read_time
    # Assume average reading speed of 200 words per minute
    (word_count / 200.0).ceil
  end

  def to_text_format
    sections = []
    
    sections << "SUBJECTIVE:\n#{subjective}" if subjective.present?
    sections << "OBJECTIVE:\n#{objective}" if objective.present?
    sections << "ASSESSMENT:\n#{assessment}" if assessment.present?
    sections << "PLAN:\n#{plan}" if plan.present?
    sections << "ADDITIONAL NOTES:\n#{additional_notes}" if additional_notes.present?
    
    sections.join("\n\n")
  end

  def duplicate_for_follow_up
    SoapNote.new(
      provider: provider,
      subjective: "Follow-up visit. Previous visit: #{encounter.start_time&.strftime('%B %d, %Y')}",
      objective: nil,
      assessment: assessment, # Carry forward assessment as starting point
      plan: nil,
      additional_notes: "Based on previous encounter #{encounter.encounter_id}"
    )
  end

  private

  def set_finalized_at
    self.finalized_at = Time.current if finalized? && finalized_at.blank?
  end

  def update_encounter_status
    return unless finalized?
    
    # Mark encounter as ready for completion if SOAP note is finalized
    encounter.update(status: 'finished') if encounter.status == 'in_progress'
  end

  def cannot_edit_finalized_note
    return unless finalized? && changed?
    
    # Allow editing of additional_notes even when finalized
    changed_attributes = self.changed_attributes.keys - ['additional_notes', 'updated_at']
    
    if changed_attributes.any?
      errors.add(:base, 'Cannot edit finalized SOAP note')
    end
  end

  def finalization_requirements
    return unless finalized?
    
    missing_sections = []
    missing_sections << 'Subjective' if subjective.blank?
    missing_sections << 'Objective' if objective.blank?
    missing_sections << 'Assessment' if assessment.blank?
    missing_sections << 'Plan' if plan.blank?
    
    if missing_sections.any?
      errors.add(:base, "Cannot finalize incomplete SOAP note. Missing: #{missing_sections.join(', ')}")
    end
  end
end