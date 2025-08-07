# frozen_string_literal: true

module JsonHelper
  def json_response
    JSON.parse(response.body, symbolize_names: true)
  end

  def expect_json_response(expected_keys = [])
    expect(response.content_type).to eq('application/json; charset=utf-8')
    expect(json_response).to be_a(Hash)
    expected_keys.each do |key|
      expect(json_response).to have_key(key.to_sym)
    end
  end

  def expect_success_response(message = nil, data_keys = [])
    expect_json_response([:success, :message])
    expect(json_response[:success]).to be true
    expect(json_response[:message]).to eq(message) if message
    
    if data_keys.any?
      expect(json_response).to have_key(:data)
      data_keys.each do |key|
        expect(json_response[:data]).to have_key(key.to_sym)
      end
    end
  end

  def expect_error_response(message = nil, status = :bad_request)
    expect(response).to have_http_status(status)
    expect_json_response([:success, :message])
    expect(json_response[:success]).to be false
    expect(json_response[:message]).to eq(message) if message
  end

  def expect_pagination_meta
    expect(json_response).to have_key(:meta)
    meta = json_response[:meta]
    expect(meta).to have_key(:current_page)
    expect(meta).to have_key(:total_pages)
    expect(meta).to have_key(:total_count)
  end

  def expect_fhir_resource(resource_type)
    expect_json_response([:resourceType])
    expect(json_response[:resourceType]).to eq(resource_type)
    expect(json_response).to have_key(:id)
    expect(json_response).to have_key(:meta)
  end

  def expect_fhir_bundle(expected_count = nil)
    expect_fhir_resource('Bundle')
    expect(json_response).to have_key(:entry)
    expect(json_response[:entry]).to be_an(Array)
    
    if expected_count
      expect(json_response[:entry].count).to eq(expected_count)
      expect(json_response[:total]).to eq(expected_count)
    end
  end
end