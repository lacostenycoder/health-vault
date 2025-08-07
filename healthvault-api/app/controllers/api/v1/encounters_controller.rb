# frozen_string_literal: true

module Api
  module V1
    class EncountersController < ApplicationController
      before_action :set_encounter, only: [:show, :update, :destroy, :fhir]
      before_action :authorize_encounter_access, only: [:show, :update, :destroy, :fhir]

      # GET /api/v1/encounters
      def index
        @encounters = build_search_scope(base_encounters_scope)
                     .includes(:patient, :provider)
                     .order(start_time: :desc)
        
        @encounters = paginate_collection(@encounters)
        
        render_success(
          serialize_collection(@encounters, EncounterSerializer),
          message: 'Encounters retrieved successfully'
        )
      end

      # GET /api/v1/encounters/:id
      def show
        encounter_data = EncounterSerializer.new(@encounter, include_relationships: true).serializable_hash[:data][:attributes]
        
        render_success(
          encounter_data,
          message: 'Encounter retrieved successfully'
        )
      end

      # POST /api/v1/encounters
      def create
        @encounter = Encounter.new(encounter_params)
        @encounter.provider = @current_provider
        
        # Ensure provider can see the patient
        authorize_patient_access(@encounter.patient) if @encounter.patient
        
        if @encounter.save
          encounter_data = EncounterSerializer.new(@encounter).serializable_hash[:data][:attributes]
          render_success(
            encounter_data,
            message: 'Encounter created successfully',
            status: :created
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@encounter))
        end
      end

      # PATCH/PUT /api/v1/encounters/:id
      def update
        unless @encounter.can_be_edited_by?(@current_provider)
          return render_forbidden
        end

        if @encounter.update(encounter_params)
          encounter_data = EncounterSerializer.new(@encounter).serializable_hash[:data][:attributes]
          render_success(
            encounter_data,
            message: 'Encounter updated successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@encounter))
        end
      end

      # DELETE /api/v1/encounters/:id
      def destroy
        unless @encounter.can_be_edited_by?(@current_provider)
          return render_forbidden
        end

        if @encounter.is_completed?
          @encounter.update!(status: 'cancelled')
          render_success(message: 'Encounter cancelled successfully')
        else
          @encounter.destroy!
          render_success(message: 'Encounter deleted successfully')
        end
      end

      # GET /api/v1/encounters/:id/fhir
      def fhir
        render_fhir_resource(@encounter)
      end

      # POST /api/v1/encounters/:id/start
      def start
        set_encounter
        authorize_encounter_access

        if @encounter.start_encounter!
          render_success(
            message: 'Encounter started successfully',
            data: { status: @encounter.status, start_time: @encounter.start_time }
          )
        else
          render_error('Unable to start encounter', status: :unprocessable_entity)
        end
      end

      # POST /api/v1/encounters/:id/finish
      def finish
        set_encounter
        authorize_encounter_access

        if @encounter.finish_encounter!
          render_success(
            message: 'Encounter finished successfully',
            data: { 
              status: @encounter.status, 
              end_time: @encounter.end_time,
              duration: @encounter.duration_formatted
            }
          )
        else
          render_error(
            'Cannot finish encounter - SOAP documentation incomplete',
            status: :unprocessable_entity,
            errors: @encounter.errors.full_messages
          )
        end
      end

      # POST /api/v1/encounters/:id/cancel
      def cancel
        set_encounter
        authorize_encounter_access

        reason = params[:reason] || 'Cancelled by provider'
        
        if @encounter.cancel_encounter!(reason)
          render_success(
            message: 'Encounter cancelled successfully',
            data: { status: @encounter.status, cancellation_reason: reason }
          )
        else
          render_error('Unable to cancel encounter', status: :unprocessable_entity)
        end
      end

      private

      def set_encounter
        @encounter = Encounter.find(params[:id])
      end

      def authorize_encounter_access
        authorize_patient_access(@encounter.patient)
      end

      def base_encounters_scope
        # Providers can only see encounters for patients they can access
        encounter_ids = Patient.joins(:encounters)
                              .where(id: accessible_patient_ids)
                              .select('encounters.id')
        
        Encounter.where(id: encounter_ids)
      end

      def accessible_patient_ids
        case @current_provider.role
        when 'administrator'
          Patient.all.select(:id)
        when 'physician', 'nurse_practitioner'
          # Can see all patients in their department
          Provider.where(department: @current_provider.department)
                  .joins(:patient_assignments)
                  .select('patients.id')
        else
          # Can only see their assigned patients
          @current_provider.patient_assignments.select(:id)
        end
      end

      def encounter_params
        params.require(:encounter).permit(
          :patient_id, :encounter_type, :priority, :location, :department,
          :reason_for_visit, :chief_complaint, :history_present_illness,
          :review_of_systems, :past_medical_history, :family_history,
          :social_history, :physical_examination, :assessment, :plan,
          :instructions, :follow_up_required, :follow_up_date,
          diagnosis_codes: [], procedure_codes: []
        )
      end

      def apply_additional_filters(scope)
        scope = scope.by_patient(params[:patient_id]) if params[:patient_id].present?
        scope = scope.by_provider(params[:provider_id]) if params[:provider_id].present?
        scope = scope.by_type(params[:encounter_type]) if params[:encounter_type].present?
        scope = scope.by_status(params[:status]) if params[:status].present?
        scope = scope.today if params[:today] == 'true'
        scope = scope.this_week if params[:this_week] == 'true'
        scope = scope.requiring_follow_up if params[:follow_up_required] == 'true'

        scope
      end
    end
  end
end