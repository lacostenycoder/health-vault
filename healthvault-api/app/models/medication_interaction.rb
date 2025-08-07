# frozen_string_literal: true

# == Schema Information
#
# Table name: medication_interactions
#
#  id                         :bigint           not null, primary key
#  medication_id              :bigint           not null
#  interacting_medication_id  :bigint           not null
#  interaction_type           :string           not null
#  severity                   :string           not null
#  description                :text
#  clinical_management        :text
#  contraindicated            :boolean          default(FALSE)
#  source                     :string
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#
# Indexes
#
#  index_medication_interactions_on_contraindicated              (contraindicated)
#  index_medication_interactions_on_interacting_medication_id    (interacting_medication_id)
#  index_medication_interactions_on_interaction_type             (interaction_type)
#  index_medication_interactions_on_medication_id                (medication_id)
#  index_medication_interactions_unique                          (medication_id,interacting_medication_id) UNIQUE
#  index_medication_interactions_on_severity                     (severity)
#
# Foreign Keys
#
#  fk_rails_... (interacting_medication_id => medications.id)
#  fk_rails_... (medication_id => medications.id)
#

class MedicationInteraction < ApplicationRecord
  # Constants
  INTERACTION_TYPES = %w[
    drug_drug drug_food drug_disease pharmacokinetic pharmacodynamic
  ].freeze

  SEVERITIES = %w[
    minor moderate major contraindicated
  ].freeze

  # Associations
  belongs_to :medication
  belongs_to :interacting_medication, class_name: 'Medication'

  # Validations
  validates :interaction_type, presence: true, inclusion: { in: INTERACTION_TYPES }
  validates :severity, presence: true, inclusion: { in: SEVERITIES }
  validates :description, presence: true
  validates :medication_id, uniqueness: { 
    scope: :interacting_medication_id,
    message: 'interaction already exists'
  }

  # Custom validations
  validate :different_medications

  # Scopes
  scope :by_severity, ->(severity) { where(severity: severity) }
  scope :contraindicated, -> { where(contraindicated: true) }
  scope :major, -> { where(severity: 'major') }
  scope :for_medication, ->(medication_id) { 
    where(medication_id: medication_id)
      .or(where(interacting_medication_id: medication_id))
  }

  # Instance methods
  def severity_level
    case severity
    when 'contraindicated' then 4
    when 'major' then 3
    when 'moderate' then 2
    when 'minor' then 1
    else 0
    end
  end

  def requires_monitoring?
    severity.in?(%w[major moderate])
  end

  def clinical_action_required?
    contraindicated? || severity == 'major'
  end

  def interaction_summary
    "#{interaction_type.humanize} interaction (#{severity.upcase}): #{description&.truncate(100)}"
  end

  private

  def different_medications
    if medication_id == interacting_medication_id
      errors.add(:interacting_medication_id, 'cannot be the same as the primary medication')
    end
  end
end