# frozen_string_literal: true

class CreateAppointments < ActiveRecord::Migration[7.1]
  def change
    create_table :appointments do |t|
      t.string :appointment_id, null: false, index: { unique: true }
      t.bigint :patient_id, null: false, index: true
      t.bigint :provider_id, null: false, index: true
      t.bigint :encounter_id, index: true
      t.string :appointment_type, null: false
      t.string :status, null: false, default: 'scheduled', index: true
      t.string :priority, default: 'routine'
      t.datetime :scheduled_at, null: false, index: true
      t.integer :duration_minutes, null: false, default: 30
      t.datetime :end_time
      t.string :location, null: false
      t.string :room_number
      t.text :reason, null: false
      t.text :notes
      t.text :patient_instructions
      t.text :preparation_required
      t.boolean :confirmation_sent, default: false
      t.boolean :reminder_sent, default: false
      t.boolean :no_show, default: false
      t.datetime :cancelled_at
      t.text :cancellation_reason
      t.bigint :rescheduled_from_id, index: true
      t.boolean :telehealth, default: false
      t.string :meeting_url
      t.datetime :check_in_time
      t.datetime :check_out_time
      t.integer :wait_time_minutes
      t.string :fhir_id, index: { unique: true, where: "fhir_id IS NOT NULL" }

      t.timestamps
    end

    add_foreign_key :appointments, :patients
    add_foreign_key :appointments, :providers
    add_foreign_key :appointments, :encounters
    add_foreign_key :appointments, :appointments, column: :rescheduled_from_id

    add_index :appointments, :appointment_type
    add_index :appointments, :priority
    add_index :appointments, :telehealth
    add_index :appointments, :no_show
    add_index :appointments, :confirmation_sent
    add_index :appointments, :reminder_sent
    add_index :appointments, [:patient_id, :scheduled_at]
    add_index :appointments, [:provider_id, :scheduled_at]
    add_index :appointments, [:scheduled_at, :status]
  end
end