# frozen_string_literal: true

module Api
  module V1
    class ProvidersController < ApplicationController
      before_action :set_provider, only: [:show, :update, :destroy]
      before_action :authorize_admin_access, only: [:create, :update, :destroy]

      # GET /api/v1/providers
      def index
        @providers = build_search_scope(Provider.active)
                    .includes(:supervisor, :supervised_providers)
                    .order(:last_name, :first_name)
        
        @providers = paginate_collection(@providers)
        
        render_success(
          serialize_collection(@providers, ProviderSerializer),
          message: 'Providers retrieved successfully'
        )
      end

      # GET /api/v1/providers/:id
      def show
        provider_data = ProviderSerializer.new(@provider, include_relationships: true).serializable_hash[:data][:attributes]
        
        render_success(
          provider_data,
          message: 'Provider retrieved successfully'
        )
      end

      # POST /api/v1/providers
      def create
        @provider = Provider.new(provider_params)
        
        if @provider.save
          provider_data = ProviderSerializer.new(@provider).serializable_hash[:data][:attributes]
          render_success(
            provider_data,
            message: 'Provider created successfully',
            status: :created
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@provider))
        end
      end

      # PATCH/PUT /api/v1/providers/:id
      def update
        if @provider.update(provider_params)
          provider_data = ProviderSerializer.new(@provider).serializable_hash[:data][:attributes]
          render_success(
            provider_data,
            message: 'Provider updated successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@provider))
        end
      end

      # DELETE /api/v1/providers/:id
      def destroy
        if @provider.patient_assignments.exists? || @provider.encounters.exists?
          @provider.deactivate!('Account deactivated by administrator')
          render_success(
            message: 'Provider deactivated successfully (has existing assignments)'
          )
        else
          @provider.destroy!
          render_success(
            message: 'Provider deleted successfully'
          )
        end
      end

      private

      def set_provider
        @provider = Provider.find(params[:id])
      end

      def authorize_admin_access
        return if @current_provider.role == 'administrator'
        
        render_forbidden
      end

      def provider_params
        params.require(:provider).permit(
          :first_name, :middle_name, :last_name, :title, :credentials,
          :specialties, :role, :license_number, :license_state, :license_expiry,
          :npi_number, :dea_number, :email, :phone, :department, :supervisor_id,
          :hire_date, :termination_date, :can_prescribe, :accepts_new_patients,
          :office_location, :biography, :education, :languages_spoken,
          office_hours: {}
        )
      end

      def apply_additional_filters(scope)
        scope = scope.where(role: params[:role]) if params[:role].present?
        scope = scope.by_department(params[:department]) if params[:department].present?
        scope = scope.by_specialty(params[:specialty]) if params[:specialty].present?
        scope = scope.can_prescribe if params[:can_prescribe] == 'true'
        scope = scope.accepting_patients if params[:accepting_patients] == 'true'
        scope = scope.where(active: params[:active]) if params.key?(:active)

        scope
      end
    end
  end
end