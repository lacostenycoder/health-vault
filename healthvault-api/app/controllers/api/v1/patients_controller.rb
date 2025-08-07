# frozen_string_literal: true

module Api
  module V1
    class PatientsController < ApplicationController
      before_action :set_patient, only: [:show, :update, :destroy, :fhir]
      before_action :authorize_patient_access, only: [:show, :update, :destroy, :fhir]

      # GET /api/v1/patients
      def index
        @patients = build_search_scope(Patient.active)
                   .includes(:preferred_provider)
                   .order(:last_name, :first_name)
        
        @patients = paginate_collection(@patients)
        
        render_success(
          serialize_collection(@patients, PatientSerializer),
          message: 'Patients retrieved successfully'
        )
      end

      # GET /api/v1/patients/:id
      def show
        patient_data = PatientSerializer.new(@patient, include_relationships: true).serializable_hash[:data][:attributes]
        
        render_success(
          patient_data,
          message: 'Patient retrieved successfully'
        )
      end

      # POST /api/v1/patients
      def create
        @patient = Patient.new(patient_params)
        
        if @patient.save
          patient_data = PatientSerializer.new(@patient).serializable_hash[:data][:attributes]
          render_success(
            patient_data,
            message: 'Patient created successfully',
            status: :created
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@patient))
        end
      end

      # PATCH/PUT /api/v1/patients/:id
      def update
        if @patient.update(patient_params)
          patient_data = PatientSerializer.new(@patient).serializable_hash[:data][:attributes]
          render_success(
            patient_data,
            message: 'Patient updated successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@patient))
        end
      end

      # DELETE /api/v1/patients/:id
      def destroy
        if @patient.encounters.exists? || @patient.observations.exists?
          @patient.deactivate!
          render_success(
            message: 'Patient deactivated successfully (has existing medical records)'
          )
        else
          @patient.destroy!
          render_success(
            message: 'Patient deleted successfully'
          )
        end
      end

      # GET /api/v1/patients/:id/fhir
      def fhir
        render_fhir_resource(@patient)
      end

      private

      def set_patient
        @patient = Patient.find(params[:id])
      end

      def authorize_patient_access
        authorize_patient_access(@patient)
      end

      def patient_params
        params.require(:patient).permit(
          :first_name, :middle_name, :last_name, :date_of_birth, :gender,
          :phone_primary, :phone_secondary, :email,
          :address_line1, :address_line2, :city, :state, :zip_code, :country,
          :emergency_contact_name, :emergency_contact_phone, :emergency_contact_relationship,
          :insurance_provider, :insurance_policy_number, :insurance_group_number,
          :primary_language, :marital_status, :occupation, :race, :ethnicity, :religion,
          :allergies, :medical_history, :current_medications, :preferred_provider_id
        )
      end

      def apply_additional_filters(scope)
        scope = scope.by_provider(params[:provider_id]) if params[:provider_id].present?
        scope = scope.by_gender(params[:gender]) if params[:gender].present?
        scope = scope.where(active: params[:active]) if params.key?(:active)
        
        if params[:min_age].present? && params[:max_age].present?
          scope = scope.by_age_range(params[:min_age].to_i, params[:max_age].to_i)
        end

        scope
      end
    end
  end
end