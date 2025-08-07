# frozen_string_literal: true

class CreateAuditLogs < ActiveRecord::Migration[7.1]
  def change
    create_table :audit_logs do |t|
      t.references :auditable, null: false, polymorphic: true, index: true
      t.bigint :user_id, index: true
      t.string :action, null: false
      t.text :details
      t.string :ip_address
      t.string :user_agent
      t.string :session_id

      t.timestamps
    end

    add_foreign_key :audit_logs, :providers, column: :user_id

    add_index :audit_logs, :action
    add_index :audit_logs, :created_at
    add_index :audit_logs, [:auditable_type, :auditable_id]
  end
end