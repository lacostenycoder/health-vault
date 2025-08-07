# frozen_string_literal: true

class CreateObservations < ActiveRecord::Migration[7.1]
  def change
    create_table :observations do |t|
      t.string :observation_id, null: false, index: { unique: true }
      t.bigint :patient_id, null: false, index: true
      t.bigint :provider_id, null: false, index: true
      t.bigint :encounter_id, index: true
      t.string :observation_type, null: false, index: true
      t.string :category, null: false, index: true
      t.string :code, null: false, index: true
      t.string :code_system, null: false, default: 'LOINC'
      t.string :display_name, null: false
      t.string :value_type, null: false
      t.decimal :value_quantity, precision: 10, scale: 3
      t.string :value_string
      t.boolean :value_boolean
      t.datetime :value_datetime
      t.string :unit
      t.decimal :reference_range_low, precision: 10, scale: 3
      t.decimal :reference_range_high, precision: 10, scale: 3
      t.string :interpretation
      t.string :status, null: false, default: 'final'
      t.datetime :effective_datetime, null: false, index: true
      t.datetime :issued_datetime
      t.text :performer_notes
      t.string :method_used
      t.string :specimen_type
      t.string :body_site
      t.boolean :critical, default: false, index: true
      t.boolean :abnormal, default: false, index: true
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :observations, :patients
    add_foreign_key :observations, :providers
    add_foreign_key :observations, :encounters

    add_index :observations, :status
    add_index :observations, :code_system
    add_index :observations, [:patient_id, :code]
    add_index :observations, [:patient_id, :category]
    add_index :observations, [:patient_id, :effective_datetime]
    add_index :observations, [:code, :effective_datetime]
  end
end