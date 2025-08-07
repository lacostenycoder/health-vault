# frozen_string_literal: true

module Api
  module V1
    class AppointmentsController < ApplicationController
      before_action :set_appointment, only: [:show, :update, :destroy, :confirm, :cancel, :reschedule, :check_in]
      before_action :authorize_appointment_access, only: [:show, :update, :destroy, :confirm, :cancel, :reschedule, :check_in]

      # GET /api/v1/appointments
      def index
        @appointments = build_search_scope(base_appointments_scope)
                       .includes(:patient, :provider)
                       .order(:scheduled_at)
        
        @appointments = paginate_collection(@appointments)
        
        render_success(
          serialize_collection(@appointments, AppointmentSerializer),
          message: 'Appointments retrieved successfully'
        )
      end

      # GET /api/v1/appointments/:id
      def show
        appointment_data = AppointmentSerializer.new(@appointment, include_relationships: true).serializable_hash[:data][:attributes]
        
        render_success(
          appointment_data,
          message: 'Appointment retrieved successfully'
        )
      end

      # POST /api/v1/appointments
      def create
        @appointment = Appointment.new(appointment_params)
        
        # Auto-assign provider if not specified but patient has preferred provider
        if @appointment.provider.blank? && @appointment.patient&.preferred_provider
          @appointment.provider = @appointment.patient.preferred_provider
        end
        
        # Ensure provider can see the patient
        authorize_patient_access(@appointment.patient) if @appointment.patient
        
        if @appointment.save
          appointment_data = AppointmentSerializer.new(@appointment).serializable_hash[:data][:attributes]
          render_success(
            appointment_data,
            message: 'Appointment scheduled successfully',
            status: :created
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@appointment))
        end
      end

      # PATCH/PUT /api/v1/appointments/:id
      def update
        unless @appointment.can_be_rescheduled?
          return render_error(
            'Appointment cannot be modified',
            status: :forbidden
          )
        end

        if @appointment.update(appointment_params)
          appointment_data = AppointmentSerializer.new(@appointment).serializable_hash[:data][:attributes]
          render_success(
            appointment_data,
            message: 'Appointment updated successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@appointment))
        end
      end

      # DELETE /api/v1/appointments/:id
      def destroy
        if @appointment.cancel_appointment!('Cancelled by staff', @current_provider)
          render_success(message: 'Appointment cancelled successfully')
        else
          render_error('Unable to cancel appointment', status: :unprocessable_entity)
        end
      end

      # POST /api/v1/appointments/:id/confirm
      def confirm
        if @appointment.confirm_appointment!
          render_success(
            message: 'Appointment confirmed successfully',
            data: { status: @appointment.status, confirmation_sent: @appointment.confirmation_sent }
          )
        else
          render_error('Unable to confirm appointment', status: :unprocessable_entity)
        end
      end

      # POST /api/v1/appointments/:id/cancel
      def cancel
        reason = params[:reason] || 'Cancelled by provider'
        
        if @appointment.cancel_appointment!(reason, @current_provider)
          render_success(
            message: 'Appointment cancelled successfully',
            data: { 
              status: @appointment.status, 
              cancellation_reason: reason,
              cancelled_at: @appointment.cancelled_at
            }
          )
        else
          render_error('Unable to cancel appointment', status: :unprocessable_entity)
        end
      end

      # POST /api/v1/appointments/:id/reschedule
      def reschedule
        new_datetime_str = params[:new_datetime]
        reason = params[:reason]

        unless new_datetime_str.present?
          return render_error(
            'New appointment datetime is required',
            status: :bad_request
          )
        end

        begin
          new_datetime = Time.parse(new_datetime_str)
        rescue ArgumentError
          return render_error(
            'Invalid datetime format',
            status: :bad_request
          )
        end

        new_appointment = @appointment.reschedule_appointment!(new_datetime, reason)
        
        if new_appointment
          appointment_data = AppointmentSerializer.new(new_appointment).serializable_hash[:data][:attributes]
          render_success(
            appointment_data,
            message: 'Appointment rescheduled successfully',
            meta: {
              original_datetime: @appointment.scheduled_at,
              new_datetime: new_datetime,
              new_appointment_id: new_appointment.id
            }
          )
        else
          render_error(
            'Unable to reschedule appointment',
            status: :unprocessable_entity,
            errors: @appointment.errors.full_messages
          )
        end
      end

      # POST /api/v1/appointments/:id/check_in
      def check_in
        if @appointment.check_in!
          render_success(
            message: 'Patient checked in successfully',
            data: {
              status: @appointment.status,
              check_in_time: @appointment.check_in_time
            }
          )
        else
          render_error(
            'Unable to check in patient',
            status: :unprocessable_entity,
            errors: @appointment.errors.full_messages
          )
        end
      end

      # POST /api/v1/appointments/:id/no_show
      def no_show
        set_appointment
        authorize_appointment_access

        if @appointment.mark_no_show!
          render_success(
            message: 'Appointment marked as no-show',
            data: { 
              status: @appointment.status,
              no_show: @appointment.no_show
            }
          )
        else
          render_error('Unable to mark as no-show', status: :unprocessable_entity)
        end
      end

      # GET /api/v1/appointments/available_slots
      def available_slots
        provider_id = params[:provider_id]
        date_str = params[:date]
        duration = params[:duration]&.to_i || 30

        unless provider_id.present? && date_str.present?
          return render_error(
            'Provider ID and date are required',
            status: :bad_request
          )
        end

        begin
          date = Date.parse(date_str)
        rescue ArgumentError
          return render_error(
            'Invalid date format',
            status: :bad_request
          )
        end

        provider = Provider.find(provider_id)
        slots = Appointment.available_slots(provider_id, date, duration)

        render_success(
          slots,
          message: 'Available appointment slots retrieved successfully',
          meta: {
            provider_id: provider_id,
            provider_name: provider.full_name,
            date: date,
            duration_minutes: duration,
            slot_count: slots.count
          }
        )
      end

      # GET /api/v1/appointments/schedule/:provider_id
      def provider_schedule
        provider = Provider.find(params[:provider_id])
        date_str = params[:date] || Date.current.to_s
        date = Date.parse(date_str)

        appointments = provider.appointments
                              .on_date(date)
                              .active
                              .order(:scheduled_at)
                              .includes(:patient)

        schedule_data = appointments.map do |appointment|
          {
            id: appointment.id,
            patient_name: appointment.patient.full_name,
            scheduled_at: appointment.scheduled_at,
            duration: appointment.duration_minutes,
            status: appointment.status,
            appointment_type: appointment.appointment_type,
            reason: appointment.reason
          }
        end

        render_success(
          schedule_data,
          message: 'Provider schedule retrieved successfully',
          meta: {
            provider_id: provider.id,
            provider_name: provider.full_name,
            date: date,
            appointment_count: schedule_data.count
          }
        )
      end

      private

      def set_appointment
        @appointment = Appointment.find(params[:id])
      end

      def authorize_appointment_access
        authorize_patient_access(@appointment.patient)
      end

      def base_appointments_scope
        # Filter appointments based on accessible patients
        appointment_ids = Patient.joins(:appointments)
                                .where(id: accessible_patient_ids)
                                .select('appointments.id')
        
        Appointment.where(id: appointment_ids)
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

      def appointment_params
        params.require(:appointment).permit(
          :patient_id, :provider_id, :appointment_type, :priority, :scheduled_at,
          :duration_minutes, :location, :room_number, :reason, :notes,
          :patient_instructions, :preparation_required, :telehealth, :meeting_url
        )
      end

      def apply_additional_filters(scope)
        scope = scope.by_patient(params[:patient_id]) if params[:patient_id].present?
        scope = scope.by_provider(params[:provider_id]) if params[:provider_id].present?
        scope = scope.by_status(params[:status]) if params[:status].present?
        scope = scope.by_type(params[:appointment_type]) if params[:appointment_type].present?
        scope = scope.today if params[:today] == 'true'
        scope = scope.this_week if params[:this_week] == 'true'
        scope = scope.upcoming if params[:upcoming] == 'true'
        scope = scope.telehealth if params[:telehealth] == 'true'

        if params[:date].present?
          date = Date.parse(params[:date])
          scope = scope.on_date(date)
        end

        scope
      end
    end
  end
end