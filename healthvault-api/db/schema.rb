# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 9) do
  create_table "appointments", force: :cascade do |t|
    t.string "appointment_id", null: false
    t.bigint "patient_id", null: false
    t.bigint "provider_id", null: false
    t.bigint "encounter_id"
    t.string "appointment_type", null: false
    t.string "status", default: "scheduled", null: false
    t.string "priority", default: "routine"
    t.datetime "scheduled_at", null: false
    t.integer "duration_minutes", default: 30, null: false
    t.datetime "end_time"
    t.string "location", null: false
    t.string "room_number"
    t.text "reason", null: false
    t.text "notes"
    t.text "patient_instructions"
    t.text "preparation_required"
    t.boolean "confirmation_sent", default: false
    t.boolean "reminder_sent", default: false
    t.boolean "no_show", default: false
    t.datetime "cancelled_at"
    t.text "cancellation_reason"
    t.bigint "rescheduled_from_id"
    t.boolean "telehealth", default: false
    t.string "meeting_url"
    t.datetime "check_in_time"
    t.datetime "check_out_time"
    t.integer "wait_time_minutes"
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["appointment_id"], name: "index_appointments_on_appointment_id", unique: true
    t.index ["appointment_type"], name: "index_appointments_on_appointment_type"
    t.index ["confirmation_sent"], name: "index_appointments_on_confirmation_sent"
    t.index ["encounter_id"], name: "index_appointments_on_encounter_id"
    t.index ["fhir_id"], name: "index_appointments_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["no_show"], name: "index_appointments_on_no_show"
    t.index ["patient_id", "scheduled_at"], name: "index_appointments_on_patient_id_and_scheduled_at"
    t.index ["patient_id"], name: "index_appointments_on_patient_id"
    t.index ["priority"], name: "index_appointments_on_priority"
    t.index ["provider_id", "scheduled_at"], name: "index_appointments_on_provider_id_and_scheduled_at"
    t.index ["provider_id"], name: "index_appointments_on_provider_id"
    t.index ["reminder_sent"], name: "index_appointments_on_reminder_sent"
    t.index ["rescheduled_from_id"], name: "index_appointments_on_rescheduled_from_id"
    t.index ["scheduled_at", "status"], name: "index_appointments_on_scheduled_at_and_status"
    t.index ["scheduled_at"], name: "index_appointments_on_scheduled_at"
    t.index ["status"], name: "index_appointments_on_status"
    t.index ["telehealth"], name: "index_appointments_on_telehealth"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.string "auditable_type", null: false
    t.integer "auditable_id", null: false
    t.bigint "user_id"
    t.string "action", null: false
    t.text "details"
    t.string "ip_address"
    t.string "user_agent"
    t.string "session_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action"], name: "index_audit_logs_on_action"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable"
    t.index ["auditable_type", "auditable_id"], name: "index_audit_logs_on_auditable_type_and_auditable_id"
    t.index ["created_at"], name: "index_audit_logs_on_created_at"
    t.index ["user_id"], name: "index_audit_logs_on_user_id"
  end

  create_table "encounters", force: :cascade do |t|
    t.string "encounter_id", null: false
    t.bigint "patient_id", null: false
    t.bigint "provider_id", null: false
    t.string "encounter_type", null: false
    t.string "status", default: "planned", null: false
    t.string "priority", default: "routine"
    t.datetime "start_time"
    t.datetime "end_time"
    t.integer "duration_minutes"
    t.string "location"
    t.string "department"
    t.text "reason_for_visit"
    t.text "chief_complaint"
    t.text "history_present_illness"
    t.text "review_of_systems"
    t.text "past_medical_history"
    t.text "family_history"
    t.text "social_history"
    t.text "physical_examination"
    t.text "assessment"
    t.text "plan"
    t.text "instructions"
    t.boolean "follow_up_required", default: false
    t.date "follow_up_date"
    t.text "diagnosis_codes"
    t.text "procedure_codes"
    t.text "billing_notes"
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["encounter_id"], name: "index_encounters_on_encounter_id", unique: true
    t.index ["encounter_type"], name: "index_encounters_on_encounter_type"
    t.index ["fhir_id"], name: "index_encounters_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["follow_up_date"], name: "index_encounters_on_follow_up_date"
    t.index ["follow_up_required"], name: "index_encounters_on_follow_up_required"
    t.index ["patient_id", "start_time"], name: "index_encounters_on_patient_id_and_start_time"
    t.index ["patient_id"], name: "index_encounters_on_patient_id"
    t.index ["priority"], name: "index_encounters_on_priority"
    t.index ["provider_id", "start_time"], name: "index_encounters_on_provider_id_and_start_time"
    t.index ["provider_id"], name: "index_encounters_on_provider_id"
    t.index ["start_time"], name: "index_encounters_on_start_time"
    t.index ["status"], name: "index_encounters_on_status"
  end

  create_table "medication_interactions", force: :cascade do |t|
    t.bigint "medication_id", null: false
    t.bigint "interacting_medication_id", null: false
    t.string "interaction_type", null: false
    t.string "severity", null: false
    t.text "description"
    t.text "clinical_management"
    t.boolean "contraindicated", default: false
    t.string "source"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contraindicated"], name: "index_medication_interactions_on_contraindicated"
    t.index ["interacting_medication_id"], name: "index_medication_interactions_on_interacting_medication_id"
    t.index ["interaction_type"], name: "index_medication_interactions_on_interaction_type"
    t.index ["medication_id", "interacting_medication_id"], name: "index_medication_interactions_unique", unique: true
    t.index ["medication_id"], name: "index_medication_interactions_on_medication_id"
    t.index ["severity"], name: "index_medication_interactions_on_severity"
  end

  create_table "medications", force: :cascade do |t|
    t.string "medication_id", null: false
    t.bigint "patient_id", null: false
    t.bigint "prescribed_by_id", null: false
    t.bigint "encounter_id"
    t.string "medication_name", null: false
    t.string "generic_name"
    t.string "brand_name"
    t.string "ndc_code"
    t.string "rxnorm_code"
    t.string "strength", null: false
    t.string "dosage_form", null: false
    t.string "route", null: false
    t.string "frequency", null: false
    t.text "dosage_instructions", null: false
    t.integer "quantity_prescribed"
    t.string "quantity_unit"
    t.integer "refills_allowed", default: 0
    t.integer "refills_remaining", default: 0
    t.integer "days_supply"
    t.string "indication"
    t.string "status", default: "active", null: false
    t.date "start_date", null: false
    t.date "end_date"
    t.datetime "prescribed_date", null: false
    t.date "last_fill_date"
    t.date "next_refill_date"
    t.string "pharmacy_name"
    t.string "pharmacy_phone"
    t.text "prescriber_notes"
    t.text "patient_instructions"
    t.text "side_effects"
    t.text "contraindications"
    t.boolean "interactions_checked", default: false
    t.boolean "allergy_checked", default: false
    t.string "pregnancy_category"
    t.boolean "controlled_substance", default: false
    t.string "dea_schedule"
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["controlled_substance"], name: "index_medications_on_controlled_substance"
    t.index ["dosage_form"], name: "index_medications_on_dosage_form"
    t.index ["encounter_id"], name: "index_medications_on_encounter_id"
    t.index ["end_date"], name: "index_medications_on_end_date"
    t.index ["fhir_id"], name: "index_medications_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["frequency"], name: "index_medications_on_frequency"
    t.index ["medication_id"], name: "index_medications_on_medication_id", unique: true
    t.index ["ndc_code"], name: "index_medications_on_ndc_code"
    t.index ["patient_id", "start_date"], name: "index_medications_on_patient_id_and_start_date"
    t.index ["patient_id", "status"], name: "index_medications_on_patient_id_and_status"
    t.index ["patient_id"], name: "index_medications_on_patient_id"
    t.index ["prescribed_by_id", "prescribed_date"], name: "index_medications_on_prescribed_by_id_and_prescribed_date"
    t.index ["prescribed_by_id"], name: "index_medications_on_prescribed_by_id"
    t.index ["route"], name: "index_medications_on_route"
    t.index ["rxnorm_code"], name: "index_medications_on_rxnorm_code"
    t.index ["start_date"], name: "index_medications_on_start_date"
    t.index ["status"], name: "index_medications_on_status"
  end

  create_table "observations", force: :cascade do |t|
    t.string "observation_id", null: false
    t.bigint "patient_id", null: false
    t.bigint "provider_id", null: false
    t.bigint "encounter_id"
    t.string "observation_type", null: false
    t.string "category", null: false
    t.string "code", null: false
    t.string "code_system", default: "LOINC", null: false
    t.string "display_name", null: false
    t.string "value_type", null: false
    t.decimal "value_quantity", precision: 10, scale: 3
    t.string "value_string"
    t.boolean "value_boolean"
    t.datetime "value_datetime"
    t.string "unit"
    t.decimal "reference_range_low", precision: 10, scale: 3
    t.decimal "reference_range_high", precision: 10, scale: 3
    t.string "interpretation"
    t.string "status", default: "final", null: false
    t.datetime "effective_datetime", null: false
    t.datetime "issued_datetime"
    t.text "performer_notes"
    t.string "method_used"
    t.string "specimen_type"
    t.string "body_site"
    t.boolean "critical", default: false
    t.boolean "abnormal", default: false
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["abnormal"], name: "index_observations_on_abnormal"
    t.index ["category"], name: "index_observations_on_category"
    t.index ["code", "effective_datetime"], name: "index_observations_on_code_and_effective_datetime"
    t.index ["code"], name: "index_observations_on_code"
    t.index ["code_system"], name: "index_observations_on_code_system"
    t.index ["critical"], name: "index_observations_on_critical"
    t.index ["effective_datetime"], name: "index_observations_on_effective_datetime"
    t.index ["encounter_id"], name: "index_observations_on_encounter_id"
    t.index ["fhir_id"], name: "index_observations_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["observation_id"], name: "index_observations_on_observation_id", unique: true
    t.index ["observation_type"], name: "index_observations_on_observation_type"
    t.index ["patient_id", "category"], name: "index_observations_on_patient_id_and_category"
    t.index ["patient_id", "code"], name: "index_observations_on_patient_id_and_code"
    t.index ["patient_id", "effective_datetime"], name: "index_observations_on_patient_id_and_effective_datetime"
    t.index ["patient_id"], name: "index_observations_on_patient_id"
    t.index ["provider_id"], name: "index_observations_on_provider_id"
    t.index ["status"], name: "index_observations_on_status"
  end

  create_table "patients", force: :cascade do |t|
    t.string "medical_record_number", null: false
    t.string "first_name", null: false
    t.string "middle_name"
    t.string "last_name", null: false
    t.date "date_of_birth", null: false
    t.string "gender", null: false
    t.string "ssn"
    t.string "phone_primary"
    t.string "phone_secondary"
    t.string "email"
    t.string "address_line1"
    t.string "address_line2"
    t.string "city"
    t.string "state"
    t.string "zip_code"
    t.string "country", default: "US"
    t.string "emergency_contact_name"
    t.string "emergency_contact_phone"
    t.string "emergency_contact_relationship"
    t.string "insurance_provider"
    t.string "insurance_policy_number"
    t.string "insurance_group_number"
    t.string "primary_language", default: "en"
    t.string "marital_status"
    t.string "occupation"
    t.string "race"
    t.string "ethnicity"
    t.string "religion"
    t.text "allergies"
    t.text "medical_history"
    t.text "current_medications"
    t.bigint "preferred_provider_id"
    t.boolean "active", default: true
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_patients_on_active"
    t.index ["date_of_birth"], name: "index_patients_on_date_of_birth"
    t.index ["email"], name: "index_patients_on_email", unique: true, where: "email IS NOT NULL"
    t.index ["fhir_id"], name: "index_patients_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["gender"], name: "index_patients_on_gender"
    t.index ["last_name", "first_name"], name: "index_patients_on_last_name_and_first_name"
    t.index ["medical_record_number"], name: "index_patients_on_medical_record_number", unique: true
    t.index ["preferred_provider_id"], name: "index_patients_on_preferred_provider_id"
    t.index ["primary_language"], name: "index_patients_on_primary_language"
    t.index ["ssn"], name: "index_patients_on_ssn", unique: true, where: "ssn IS NOT NULL"
    t.index ["zip_code"], name: "index_patients_on_zip_code"
  end

  create_table "providers", force: :cascade do |t|
    t.string "provider_id", null: false
    t.string "first_name", null: false
    t.string "middle_name"
    t.string "last_name", null: false
    t.string "title"
    t.string "credentials"
    t.text "specialties"
    t.string "role", null: false
    t.string "license_number"
    t.string "license_state"
    t.date "license_expiry"
    t.string "npi_number"
    t.string "dea_number"
    t.string "email", null: false
    t.string "phone"
    t.string "department"
    t.bigint "supervisor_id"
    t.date "hire_date"
    t.date "termination_date"
    t.boolean "active", default: true
    t.boolean "can_prescribe", default: false
    t.boolean "accepts_new_patients", default: true
    t.string "office_location"
    t.text "office_hours"
    t.text "biography"
    t.text "education"
    t.text "languages_spoken"
    t.string "fhir_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepts_new_patients"], name: "index_providers_on_accepts_new_patients"
    t.index ["active"], name: "index_providers_on_active"
    t.index ["can_prescribe"], name: "index_providers_on_can_prescribe"
    t.index ["department"], name: "index_providers_on_department"
    t.index ["email"], name: "index_providers_on_email", unique: true
    t.index ["fhir_id"], name: "index_providers_on_fhir_id", unique: true, where: "fhir_id IS NOT NULL"
    t.index ["last_name", "first_name"], name: "index_providers_on_last_name_and_first_name"
    t.index ["npi_number"], name: "index_providers_on_npi_number", unique: true, where: "npi_number IS NOT NULL"
    t.index ["provider_id"], name: "index_providers_on_provider_id", unique: true
    t.index ["role"], name: "index_providers_on_role"
    t.index ["supervisor_id"], name: "index_providers_on_supervisor_id"
  end

  create_table "soap_notes", force: :cascade do |t|
    t.bigint "encounter_id", null: false
    t.bigint "provider_id", null: false
    t.text "subjective"
    t.text "objective"
    t.text "assessment"
    t.text "plan"
    t.text "additional_notes"
    t.boolean "finalized", default: false
    t.datetime "finalized_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["encounter_id", "provider_id"], name: "index_soap_notes_on_encounter_id_and_provider_id", unique: true
    t.index ["encounter_id"], name: "index_soap_notes_on_encounter_id"
    t.index ["finalized"], name: "index_soap_notes_on_finalized"
    t.index ["finalized_at"], name: "index_soap_notes_on_finalized_at"
    t.index ["provider_id"], name: "index_soap_notes_on_provider_id"
  end

  add_foreign_key "appointments", "appointments", column: "rescheduled_from_id"
  add_foreign_key "appointments", "encounters"
  add_foreign_key "appointments", "patients"
  add_foreign_key "appointments", "providers"
  add_foreign_key "audit_logs", "providers", column: "user_id"
  add_foreign_key "encounters", "patients"
  add_foreign_key "encounters", "providers"
  add_foreign_key "medication_interactions", "medications"
  add_foreign_key "medication_interactions", "medications", column: "interacting_medication_id"
  add_foreign_key "medications", "encounters"
  add_foreign_key "medications", "patients"
  add_foreign_key "medications", "providers", column: "prescribed_by_id"
  add_foreign_key "observations", "encounters"
  add_foreign_key "observations", "patients"
  add_foreign_key "observations", "providers"
  add_foreign_key "patients", "providers", column: "preferred_provider_id"
  add_foreign_key "providers", "providers", column: "supervisor_id"
  add_foreign_key "soap_notes", "encounters"
  add_foreign_key "soap_notes", "providers"
end
