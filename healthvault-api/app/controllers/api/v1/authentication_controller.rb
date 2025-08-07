# frozen_string_literal: true

module Api
  module V1
    class AuthenticationController < ApplicationController
      skip_before_action :authenticate_request, only: [:login]

      # POST /api/v1/auth/login
      def login
        email = params[:email]
        password = params[:password]

        unless email.present? && password.present?
          return render_error(
            'Email and password are required',
            status: :bad_request
          )
        end

        provider = Provider.find_by(email: email.downcase)
        
        unless provider&.authenticate(password) # Assumes you'll add has_secure_password to Provider model
          return render_error(
            'Invalid email or password',
            status: :unauthorized
          )
        end

        unless provider.is_active?
          return render_error(
            'Account is inactive',
            status: :forbidden
          )
        end

        # Generate JWT token
        token_payload = {
          provider_id: provider.id,
          email: provider.email,
          role: provider.role,
          issued_at: Time.current.to_i,
          expires_at: 24.hours.from_now.to_i
        }

        token = JWT.encode(token_payload, Rails.application.secret_key_base, 'HS256')

        # Log successful login
        AuditLog.create!(
          auditable: provider,
          user: provider,
          action: 'login',
          details: {
            login_time: Time.current,
            success: true
          },
          ip_address: request.remote_ip,
          user_agent: request.user_agent
        )

        render_success(
          {
            token: token,
            provider: {
              id: provider.id,
              name: provider.full_name,
              email: provider.email,
              role: provider.role,
              department: provider.department,
              can_prescribe: provider.can_prescribe?
            },
            expires_at: token_payload[:expires_at]
          },
          message: 'Login successful'
        )
      end

      # POST /api/v1/auth/logout
      def logout
        # In a more sophisticated implementation, you would blacklist the token
        # For now, we'll just log the logout action
        
        AuditLog.create!(
          auditable: @current_provider,
          user: @current_provider,
          action: 'logout',
          details: {
            logout_time: Time.current
          },
          ip_address: request.remote_ip,
          user_agent: request.user_agent
        )

        render_success(
          message: 'Logout successful'
        )
      end

      # POST /api/v1/auth/refresh
      def refresh
        # Extract current token
        token = request.headers['Authorization']&.split(' ')&.last
        
        begin
          decoded_token = JWT.decode(token, Rails.application.secret_key_base, true, algorithm: 'HS256')
          current_payload = decoded_token.first
          
          # Check if token is close to expiring (within 1 hour)
          expires_at = Time.at(current_payload['expires_at'])
          if expires_at > 1.hour.from_now
            return render_error(
              'Token refresh not needed yet',
              status: :bad_request
            )
          end

          # Generate new token
          new_payload = {
            provider_id: current_payload['provider_id'],
            email: current_payload['email'],
            role: current_payload['role'],
            issued_at: Time.current.to_i,
            expires_at: 24.hours.from_now.to_i
          }

          new_token = JWT.encode(new_payload, Rails.application.secret_key_base, 'HS256')

          # Log token refresh
          AuditLog.create!(
            auditable: @current_provider,
            user: @current_provider,
            action: 'token_refresh',
            details: {
              refresh_time: Time.current,
              old_expires_at: expires_at,
              new_expires_at: Time.at(new_payload[:expires_at])
            },
            ip_address: request.remote_ip,
            user_agent: request.user_agent
          )

          render_success(
            {
              token: new_token,
              expires_at: new_payload[:expires_at]
            },
            message: 'Token refreshed successfully'
          )

        rescue JWT::ExpiredSignature
          render_error(
            'Token has expired. Please login again.',
            status: :unauthorized
          )
        rescue JWT::DecodeError
          render_error(
            'Invalid token',
            status: :unauthorized
          )
        end
      end

      # GET /api/v1/auth/profile
      def profile
        provider_data = {
          id: @current_provider.id,
          provider_id: @current_provider.provider_id,
          name: @current_provider.full_name,
          email: @current_provider.email,
          role: @current_provider.role,
          department: @current_provider.department,
          specialties: @current_provider.specialty_list,
          can_prescribe: @current_provider.can_prescribe?,
          accepts_new_patients: @current_provider.accepts_new_patients,
          office_location: @current_provider.office_location,
          phone: @current_provider.phone,
          languages_spoken: @current_provider.languages_list,
          years_experience: @current_provider.years_of_experience,
          patient_count: @current_provider.patient_load
        }

        render_success(
          provider_data,
          message: 'Profile retrieved successfully'
        )
      end

      # POST /api/v1/auth/change_password
      def change_password
        current_password = params[:current_password]
        new_password = params[:new_password]
        new_password_confirmation = params[:new_password_confirmation]

        unless current_password.present? && new_password.present? && new_password_confirmation.present?
          return render_error(
            'Current password, new password, and confirmation are required',
            status: :bad_request
          )
        end

        unless @current_provider.authenticate(current_password)
          return render_error(
            'Current password is incorrect',
            status: :unauthorized
          )
        end

        unless new_password == new_password_confirmation
          return render_error(
            'New password and confirmation do not match',
            status: :bad_request
          )
        end

        if new_password.length < 8
          return render_error(
            'New password must be at least 8 characters long',
            status: :bad_request
          )
        end

        @current_provider.password = new_password
        @current_provider.password_confirmation = new_password_confirmation

        if @current_provider.save
          # Log password change
          AuditLog.create!(
            auditable: @current_provider,
            user: @current_provider,
            action: 'password_change',
            details: {
              changed_at: Time.current
            },
            ip_address: request.remote_ip,
            user_agent: request.user_agent
          )

          render_success(
            message: 'Password changed successfully'
          )
        else
          render_unprocessable_entity(ActiveRecord::RecordInvalid.new(@current_provider))
        end
      end

      # GET /api/v1/auth/permissions
      def permissions
        permissions = {
          can_view_all_patients: @current_provider.role.in?(%w[administrator physician nurse_practitioner]),
          can_create_providers: @current_provider.role == 'administrator',
          can_prescribe_medications: @current_provider.can_prescribe?,
          can_schedule_appointments: true,
          can_access_reports: @current_provider.role.in?(%w[administrator physician]),
          can_modify_system_settings: @current_provider.role == 'administrator',
          accessible_departments: accessible_departments,
          max_appointment_duration: max_appointment_duration
        }

        render_success(
          permissions,
          message: 'Permissions retrieved successfully'
        )
      end

      private

      def accessible_departments
        case @current_provider.role
        when 'administrator'
          Provider.distinct.pluck(:department).compact
        when 'physician', 'nurse_practitioner'
          [@current_provider.department].compact
        else
          [@current_provider.department].compact
        end
      end

      def max_appointment_duration
        case @current_provider.role
        when 'physician'
          480 # 8 hours
        when 'nurse_practitioner', 'physician_assistant'
          240 # 4 hours
        else
          120 # 2 hours
        end
      end
    end
  end
end