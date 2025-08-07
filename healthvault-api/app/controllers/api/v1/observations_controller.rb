# frozen_string_literal: true

module Api
  module V1
    class ObservationsController < ApplicationController
      before_action :set_observation, only: [:show, :update, :destroy, :fhir]
      before_action :authorize_observation_access, only: [:show, :update, :destroy, :fhir]

      # GET /api/v1/observations
      def index
        @observations = build_search_scope(base_observations_scope)
                       .includes(:patient, :provider, :encounter)
                       .order(effective_datetime: :desc)
        
        @observations = paginate_collection(@observations)
        
        render_success(
          serialize_collection(@observations, ObservationSerializer),
          message: 'Observations retrieved successfully'
        )
      end

      # GET /api/v1/observations/:id
      def show
        observation_data = ObservationSerializer.new(@observation, include_relationships: true).serializable_hash[:data][:attributes]
        
        render_success(
          observation_data,
          message: 'Observation retrieved successfully'
        )
      end

      # POST /api/v1/observations
      def create
        @observation = Observation.new(observation_params)
        @observation.provider = @current_provider
        
        # Ensure provider can see the patient
        authorize_patient_access(@observation.patient) if @observation.patient
        
        if @observation.save
          observation_data = ObservationSerializer.new(@observation).serializable_hash[:data][:attributes]
          render_success(
            observation_data,
            message: 'Observation created successfully',
            status: :created
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@observation))
        end
      end

      # PATCH/PUT /api/v1/observations/:id
      def update
        unless @observation.can_be_amended?
          return render_error(
            'Cannot modify finalized observation. Use amendment endpoint instead.',
            status: :forbidden
          )
        end

        if @observation.update(observation_params)
          observation_data = ObservationSerializer.new(@observation).serializable_hash[:data][:attributes]
          render_success(
            observation_data,
            message: 'Observation updated successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@observation))
        end
      end

      # DELETE /api/v1/observations/:id
      def destroy
        if @observation.status == 'final'
          @observation.update!(status: 'cancelled')
          render_success(message: 'Observation cancelled successfully')
        else
          @observation.destroy!
          render_success(message: 'Observation deleted successfully')
        end
      end

      # GET /api/v1/observations/:id/fhir
      def fhir
        render_fhir_resource(@observation)
      end

      # POST /api/v1/observations/:id/amend
      def amend
        set_observation
        authorize_observation_access

        new_value = params[:new_value]
        reason = params[:reason]

        if new_value.blank? || reason.blank?
          return render_error(
            'New value and reason are required for amendments',
            status: :bad_request
          )
        end

        if @observation.amend_observation!(new_value, reason, @current_provider)
          render_success(
            message: 'Observation amended successfully',
            data: {
              original_value: @observation.saved_changes['value_quantity']&.first,
              new_value: @observation.display_value,
              reason: reason
            }
          )
        else
          render_error(
            'Unable to amend observation',
            status: :unprocessable_entity,
            errors: @observation.errors.full_messages
          )
        end
      end

      # POST /api/v1/observations/:id/review
      def review
        set_observation
        authorize_observation_access

        @observation.mark_as_reviewed!(@current_provider)
        
        render_success(
          message: 'Observation marked as reviewed',
          data: { reviewed_by: @current_provider.full_name, reviewed_at: Time.current }
        )
      end

      # GET /api/v1/observations/trending
      def trending
        patient_id = params[:patient_id]
        code = params[:code]
        days = params[:days]&.to_i || 30

        unless patient_id.present? && code.present?
          return render_error(
            'Patient ID and observation code are required',
            status: :bad_request
          )
        end

        patient = Patient.find(patient_id)
        authorize_patient_access(patient)

        trending_data = Observation.trending_values(patient_id, code, days)
                                  .map do |obs|
          {
            date: obs.effective_datetime.to_date,
            value: obs.value_quantity,
            unit: obs.unit,
            interpretation: obs.interpretation
          }
        end

        render_success(
          trending_data,
          message: 'Trending data retrieved successfully',
          meta: {
            patient_id: patient_id,
            code: code,
            days: days,
            data_points: trending_data.count
          }
        )
      end

      # GET /api/v1/observations/vitals/:patient_id
      def latest_vitals
        patient = Patient.find(params[:patient_id])
        authorize_patient_access(patient)

        vitals = Observation.latest_vitals(patient.id)
        
        vitals_data = vitals.transform_values do |vital|
          {
            value: vital.display_value,
            effective_date: vital.effective_datetime,
            status: vital.status,
            abnormal: vital.abnormal?,
            critical: vital.critical?
          }
        end

        render_success(
          vitals_data,
          message: 'Latest vitals retrieved successfully'
        )
      end

      private

      def set_observation
        @observation = Observation.find(params[:id])
      end

      def authorize_observation_access
        authorize_patient_access(@observation.patient)
      end

      def base_observations_scope
        # Similar to encounters - filter based on accessible patients
        observation_ids = Patient.joins(:observations)
                                .where(id: accessible_patient_ids)
                                .select('observations.id')
        
        Observation.where(id: observation_ids)
      end

      def accessible_patient_ids
        case @current_provider.role
        when 'administrator'
          Patient.all.select(:id)
        when 'physician', 'nurse_practitioner'
          Provider.where(department: @current_provider.department)
                  .joins(:patient_assignments)
                  .select('patients.id')
        else
          @current_provider.patient_assignments.select(:id)
        end
      end

      def observation_params
        params.require(:observation).permit(
          :patient_id, :encounter_id, :observation_type, :category, :code,
          :code_system, :display_name, :value_type, :value_quantity, :value_string,
          :value_boolean, :value_datetime, :unit, :reference_range_low,
          :reference_range_high, :interpretation, :status, :effective_datetime,
          :performer_notes, :method_used, :specimen_type, :body_site
        )
      end

      def apply_additional_filters(scope)
        scope = scope.by_patient(params[:patient_id]) if params[:patient_id].present?
        scope = scope.by_category(params[:category]) if params[:category].present?
        scope = scope.by_type(params[:observation_type]) if params[:observation_type].present?
        scope = scope.by_code(params[:code]) if params[:code].present?
        scope = scope.critical if params[:critical] == 'true'
        scope = scope.abnormal if params[:abnormal] == 'true'
        scope = scope.final if params[:final_only] == 'true'
        scope = scope.recent(params[:recent_days].to_i) if params[:recent_days].present?

        scope
      end
    end
  end
end