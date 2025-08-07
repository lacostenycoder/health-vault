# frozen_string_literal: true

class HomeController < ApplicationController
  skip_before_action :authenticate_request

  def index
    render json: {
      message: 'HealthVault EHR API',
      version: '1.0.0',
      status: 'operational',
      documentation: '/api-docs',
      timestamp: Time.current.iso8601
    }
  end
end