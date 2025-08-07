# frozen_string_literal: true

class CreateMedications < ActiveRecord::Migration[7.1]
  def change
    create_table :medications do |t|
      t.string :medication_id, null: false, index: { unique: true }
      t.bigint :patient_id, null: false, index: true
      t.bigint :prescribed_by_id, null: false, index: true
      t.bigint :encounter_id, index: true
      t.string :medication_name, null: false
      t.string :generic_name
      t.string :brand_name
      t.string :ndc_code, index: true
      t.string :rxnorm_code, index: true
      t.string :strength, null: false
      t.string :dosage_form, null: false
      t.string :route, null: false
      t.string :frequency, null: false
      t.text :dosage_instructions, null: false
      t.integer :quantity_prescribed
      t.string :quantity_unit
      t.integer :refills_allowed, default: 0
      t.integer :refills_remaining, default: 0
      t.integer :days_supply
      t.string :indication
      t.string :status, null: false, default: 'active', index: true
      t.date :start_date, null: false
      t.date :end_date
      t.datetime :prescribed_date, null: false
      t.date :last_fill_date
      t.date :next_refill_date
      t.string :pharmacy_name
      t.string :pharmacy_phone
      t.text :prescriber_notes
      t.text :patient_instructions
      t.text :side_effects
      t.text :contraindications
      t.boolean :interactions_checked, default: false
      t.boolean :allergy_checked, default: false
      t.string :pregnancy_category
      t.boolean :controlled_substance, default: false
      t.string :dea_schedule
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :medications, :patients
    add_foreign_key :medications, :providers, column: :prescribed_by_id
    add_foreign_key :medications, :encounters

    add_index :medications, :dosage_form
    add_index :medications, :route
    add_index :medications, :frequency
    add_index :medications, :start_date
    add_index :medications, :end_date
    add_index :medications, :controlled_substance
    add_index :medications, [:patient_id, :status]
    add_index :medications, [:patient_id, :start_date]
    add_index :medications, [:prescribed_by_id, :prescribed_date]
  end
end