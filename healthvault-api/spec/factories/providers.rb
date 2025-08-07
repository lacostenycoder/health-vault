# frozen_string_literal: true

FactoryBot.define do
  factory :provider do
    sequence(:provider_id) { |n| "PR%06d" % n }
    first_name { Faker::Name.first_name }
    last_name { Faker::Name.last_name }
    email { Faker::Internet.unique.email }
    role { 'physician' }
    department { 'internal_medicine' }
    hire_date { 1.year.ago.to_date }
    active { true }
    phone { Faker::PhoneNumber.phone_number }
    
    # Add password attributes if using has_secure_password
    # password { 'password123' }
    # password_confirmation { 'password123' }

    trait :with_credentials do
      title { 'Dr.' }
      credentials { 'MD' }
      license_number { Faker::Alphanumeric.alpha(number: 8).upcase }
      license_state { Faker::Address.state_abbr }
      license_expiry { 2.years.from_now.to_date }
      npi_number { Faker::Number.number(digits: 10).to_s }
    end

    trait :can_prescribe do
      can_prescribe { true }
      dea_number { "#{Faker::Alphanumeric.alpha(number: 2).upcase}#{Faker::Number.number(digits: 7)}" }
    end

    trait :administrator do
      role { 'administrator' }
      department { 'administration' }
    end

    trait :nurse_practitioner do
      role { 'nurse_practitioner' }
      credentials { 'NP' }
      can_prescribe { true }
    end

    trait :nurse do
      role { 'nurse' }
      credentials { 'RN' }
      can_prescribe { false }
    end

    trait :with_supervisor do
      association :supervisor, factory: :provider, strategy: :build
    end

    trait :inactive do
      active { false }
      termination_date { 1.month.ago.to_date }
    end

    trait :with_specialties do
      specialties { 'cardiology, internal medicine' }
    end

    trait :with_office_hours do
      office_hours do
        {
          monday: { open: '08:00', close: '17:00', closed: false },
          tuesday: { open: '08:00', close: '17:00', closed: false },
          wednesday: { open: '08:00', close: '17:00', closed: false },
          thursday: { open: '08:00', close: '17:00', closed: false },
          friday: { open: '08:00', close: '17:00', closed: false },
          saturday: { closed: true },
          sunday: { closed: true }
        }
      end
    end
  end
end