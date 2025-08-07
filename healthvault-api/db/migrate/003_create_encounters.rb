# frozen_string_literal: true

class CreateEncounters < ActiveRecord::Migration[7.1]
  def change
    create_table :encounters do |t|
      t.string :encounter_id, null: false, index: { unique: true }
      t.bigint :patient_id, null: false, index: true
      t.bigint :provider_id, null: false, index: true
      t.string :encounter_type, null: false
      t.string :status, null: false, default: 'planned'
      t.string :priority, default: 'routine'
      t.datetime :start_time, index: true
      t.datetime :end_time
      t.integer :duration_minutes
      t.string :location
      t.string :department
      t.text :reason_for_visit
      t.text :chief_complaint
      t.text :history_present_illness
      t.text :review_of_systems
      t.text :past_medical_history
      t.text :family_history
      t.text :social_history
      t.text :physical_examination
      t.text :assessment
      t.text :plan
      t.text :instructions
      t.boolean :follow_up_required, default: false
      t.date :follow_up_date
      t.text :diagnosis_codes # JSON array of ICD-10 codes
      t.text :procedure_codes # JSON array of CPT codes
      t.text :billing_notes
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :encounters, :patients
    add_foreign_key :encounters, :providers
    
    add_index :encounters, :encounter_type
    add_index :encounters, :status
    add_index :encounters, :priority
    add_index :encounters, :follow_up_required
    add_index :encounters, :follow_up_date
    add_index :encounters, [:patient_id, :start_time]
    add_index :encounters, [:provider_id, :start_time]
  end
end