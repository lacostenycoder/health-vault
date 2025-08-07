# frozen_string_literal: true

class CreateMedicationInteractions < ActiveRecord::Migration[7.1]
  def change
    create_table :medication_interactions do |t|
      t.bigint :medication_id, null: false, index: true
      t.bigint :interacting_medication_id, null: false, index: true
      t.string :interaction_type, null: false
      t.string :severity, null: false
      t.text :description
      t.text :clinical_management
      t.boolean :contraindicated, default: false
      t.string :source
      
      t.timestamps
    end

    add_foreign_key :medication_interactions, :medications
    add_foreign_key :medication_interactions, :medications, column: :interacting_medication_id

    add_index :medication_interactions, :interaction_type
    add_index :medication_interactions, :severity
    add_index :medication_interactions, :contraindicated
    add_index :medication_interactions, [:medication_id, :interacting_medication_id], 
              name: 'index_medication_interactions_unique',
              unique: true
  end
end