# frozen_string_literal: true

class CreateProviders < ActiveRecord::Migration[7.1]
  def change
    create_table :providers do |t|
      t.string :provider_id, null: false, index: { unique: true }
      t.string :first_name, null: false
      t.string :middle_name
      t.string :last_name, null: false
      t.string :title
      t.string :credentials
      t.text :specialties
      t.string :role, null: false
      t.string :license_number
      t.string :license_state
      t.date :license_expiry
      t.string :npi_number, index: { unique: true, where: "npi_number IS NOT NULL" }
      t.string :dea_number
      t.string :email, null: false, index: { unique: true }
      t.string :phone
      t.string :department
      t.bigint :supervisor_id, index: true
      t.date :hire_date
      t.date :termination_date
      t.boolean :active, default: true
      t.boolean :can_prescribe, default: false
      t.boolean :accepts_new_patients, default: true
      t.string :office_location
      t.text :office_hours
      t.text :biography
      t.text :education
      t.text :languages_spoken
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :providers, :providers, column: :supervisor_id
    
    add_index :providers, :role
    add_index :providers, :department
    add_index :providers, :active
    add_index :providers, :can_prescribe
    add_index :providers, :accepts_new_patients
    add_index :providers, [:last_name, :first_name]
  end
end