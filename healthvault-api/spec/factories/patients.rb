# frozen_string_literal: true

FactoryBot.define do
  factory :patient do
    sequence(:medical_record_number) { |n| "MRN%06d" % n }
    first_name { Faker::Name.first_name }
    last_name { Faker::Name.last_name }
    date_of_birth { Faker::Date.birthday(min_age: 18, max_age: 80) }
    gender { %w[male female].sample }
    phone_primary { Faker::PhoneNumber.phone_number }
    email { Faker::Internet.email }
    address_line1 { Faker::Address.street_address }
    city { Faker::Address.city }
    state { Faker::Address.state_abbr }
    zip_code { Faker::Address.zip_code }
    primary_language { 'en' }
    active { true }

    trait :with_preferred_provider do
      association :preferred_provider, factory: :provider, strategy: :build
    end

    trait :pediatric do
      date_of_birth { Faker::Date.birthday(min_age: 1, max_age: 17) }
    end

    trait :elderly do
      date_of_birth { Faker::Date.birthday(min_age: 65, max_age: 90) }
    end

    trait :with_insurance do
      insurance_provider { 'Blue Cross Blue Shield' }
      insurance_policy_number { Faker::Alphanumeric.alphanumeric(number: 12).upcase }
      insurance_group_number { Faker::Alphanumeric.alphanumeric(number: 8).upcase }
    end

    trait :with_emergency_contact do
      emergency_contact_name { Faker::Name.name }
      emergency_contact_phone { Faker::PhoneNumber.phone_number }
      emergency_contact_relationship { 'spouse' }
    end

    trait :with_allergies do
      allergies { 'penicillin, shellfish, latex' }
    end

    trait :with_medical_history do
      medical_history { 'Hypertension, Type 2 diabetes, History of myocardial infarction' }
      current_medications { 'Metformin 500mg BID, Lisinopril 10mg daily, Aspirin 81mg daily' }
    end

    trait :inactive do
      active { false }
    end

    trait :male do
      gender { 'male' }
    end

    trait :female do
      gender { 'female' }
    end

    trait :spanish_speaking do
      primary_language { 'es' }
    end

    trait :with_complete_demographics do
      middle_name { Faker::Name.middle_name }
      marital_status { %w[single married divorced widowed].sample }
      occupation { Faker::Job.title }
      race { %w[white black_african_american asian american_indian_alaska_native].sample }
      ethnicity { %w[hispanic_latino not_hispanic_latino].sample }
      religion { %w[christian catholic jewish muslim hindu buddhist other].sample }
    end
  end
end