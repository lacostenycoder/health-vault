# frozen_string_literal: true

class CreateSoapNotes < ActiveRecord::Migration[7.1]
  def change
    create_table :soap_notes do |t|
      t.bigint :encounter_id, null: false, index: true
      t.bigint :provider_id, null: false, index: true
      t.text :subjective
      t.text :objective
      t.text :assessment
      t.text :plan
      t.text :additional_notes
      t.boolean :finalized, default: false
      t.datetime :finalized_at
      
      t.timestamps
    end

    add_foreign_key :soap_notes, :encounters
    add_foreign_key :soap_notes, :providers

    add_index :soap_notes, :finalized
    add_index :soap_notes, :finalized_at
    add_index :soap_notes, [:encounter_id, :provider_id], unique: true
  end
end