# frozen_string_literal: true

class CreatePatients < ActiveRecord::Migration[7.1]
  def change
    create_table :patients do |t|
      t.string :medical_record_number, null: false, index: { unique: true }
      t.string :first_name, null: false
      t.string :middle_name
      t.string :last_name, null: false
      t.date :date_of_birth, null: false
      t.string :gender, null: false
      t.string :ssn, index: { unique: true, where: "ssn IS NOT NULL" }
      t.string :phone_primary
      t.string :phone_secondary
      t.string :email, index: { unique: true, where: "email IS NOT NULL" }
      t.string :address_line1
      t.string :address_line2
      t.string :city
      t.string :state
      t.string :zip_code
      t.string :country, default: 'US'
      t.string :emergency_contact_name
      t.string :emergency_contact_phone
      t.string :emergency_contact_relationship
      t.string :insurance_provider
      t.string :insurance_policy_number
      t.string :insurance_group_number
      t.string :primary_language, default: 'en'
      t.string :marital_status
      t.string :occupation
      t.string :race
      t.string :ethnicity
      t.string :religion
      t.text :allergies
      t.text :medical_history
      t.text :current_medications
      t.bigint :preferred_provider_id, index: true
      t.boolean :active, default: true
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :patients, :providers, column: :preferred_provider_id
    
    add_index :patients, :date_of_birth
    add_index :patients, :gender
    add_index :patients, :active
    add_index :patients, :primary_language
    add_index :patients, [:last_name, :first_name]
    add_index :patients, :zip_code
  end
end