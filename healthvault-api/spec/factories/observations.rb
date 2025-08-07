# frozen_string_literal: true

FactoryBot.define do
  factory :observation do
    sequence(:observation_id) { |n| "OBS%08d" % n }
    association :patient
    association :provider
    observation_type { 'vital_signs' }
    category { 'vital_signs' }
    code { '8480-6' } # Systolic blood pressure
    code_system { 'LOINC' }
    display_name { 'Systolic blood pressure' }
    value_type { 'quantity' }
    value_quantity { 120.0 }
    unit { 'mmHg' }
    reference_range_low { 90.0 }
    reference_range_high { 140.0 }
    status { 'final' }
    effective_datetime { Time.current }

    trait :with_encounter do
      association :encounter
    end

    trait :critical do
      critical { true }
      abnormal { true }
      value_quantity { 200.0 } # Critical high BP
      interpretation { 'high' }
    end

    trait :abnormal do
      abnormal { true }
      value_quantity { 150.0 }
      interpretation { 'high' }
    end

    trait :normal do
      abnormal { false }
      critical { false }
      value_quantity { 120.0 }
      interpretation { 'normal' }
    end

    trait :diastolic_bp do
      code { '8462-4' }
      display_name { 'Diastolic blood pressure' }
      value_quantity { 80.0 }
      reference_range_low { 60.0 }
      reference_range_high { 90.0 }
    end

    trait :heart_rate do
      code { '8867-4' }
      display_name { 'Heart rate' }
      value_quantity { 72.0 }
      unit { 'beats/min' }
      reference_range_low { 60.0 }
      reference_range_high { 100.0 }
    end

    trait :body_temperature do
      code { '8310-5' }
      display_name { 'Body temperature' }
      value_quantity { 98.6 }
      unit { 'degF' }
      reference_range_low { 97.0 }
      reference_range_high { 99.0 }
    end

    trait :laboratory do
      observation_type { 'laboratory_result' }
      category { 'laboratory' }
      code { '33747-0' }
      display_name { 'Hemoglobin' }
      value_quantity { 14.0 }
      unit { 'g/dL' }
      reference_range_low { 12.0 }
      reference_range_high { 16.0 }
      specimen_type { 'blood' }
    end

    trait :creatinine do
      observation_type { 'laboratory_result' }
      category { 'laboratory' }
      code { '2160-0' }
      display_name { 'Creatinine' }
      value_quantity { 1.0 }
      unit { 'mg/dL' }
      reference_range_low { 0.7 }
      reference_range_high { 1.3 }
    end

    trait :glucose do
      observation_type { 'laboratory_result' }
      category { 'laboratory' }
      code { '2339-0' }
      display_name { 'Glucose' }
      value_quantity { 100.0 }
      unit { 'mg/dL' }
      reference_range_low { 70.0 }
      reference_range_high { 100.0 }
    end

    trait :string_value do
      value_type { 'string' }
      value_quantity { nil }
      value_string { 'Normal' }
      unit { nil }
    end

    trait :boolean_value do
      value_type { 'boolean' }
      value_quantity { nil }
      value_boolean { true }
      display_name { 'Test positive' }
      unit { nil }
    end

    trait :preliminary do
      status { 'preliminary' }
    end

    trait :amended do
      status { 'amended' }
    end

    trait :cancelled do
      status { 'cancelled' }
    end
  end
end