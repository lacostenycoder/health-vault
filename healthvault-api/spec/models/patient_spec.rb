# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Patient, type: :model do
  describe 'associations' do
    it { should belong_to(:preferred_provider).class_name('Provider').optional }
    it { should have_many(:encounters).dependent(:restrict_with_error) }
    it { should have_many(:observations).dependent(:restrict_with_error) }
    it { should have_many(:medications).dependent(:restrict_with_error) }
    it { should have_many(:appointments).dependent(:restrict_with_error) }
    it { should have_many(:audit_logs).dependent(:destroy) }
  end

  describe 'validations' do
    subject { build(:patient) }

    it { should validate_presence_of(:medical_record_number) }
    it { should validate_uniqueness_of(:medical_record_number) }
    it { should validate_presence_of(:first_name) }
    it { should validate_presence_of(:last_name) }
    it { should validate_presence_of(:date_of_birth) }
    it { should validate_presence_of(:gender) }
    it { should validate_inclusion_of(:gender).in_array(%w[male female other unknown]) }

    context 'email validation' do
      it { should allow_value('test@example.com').for(:email) }
      it { should allow_value('').for(:email) }
      it { should allow_value(nil).for(:email) }
      it { should_not allow_value('invalid-email').for(:email) }
    end

    context 'phone validation' do
      it { should allow_value('555-123-4567').for(:phone_primary) }
      it { should allow_value('+1-555-123-4567').for(:phone_primary) }
      it { should allow_value('(555) 123-4567').for(:phone_primary) }
      it { should_not allow_value('abc').for(:phone_primary) }
    end

    context 'SSN validation' do
      it { should allow_value('123-45-6789').for(:ssn) }
      it { should allow_value('').for(:ssn) }
      it { should allow_value(nil).for(:ssn) }
      it { should_not allow_value('123456789').for(:ssn) }
      it { should_not allow_value('123-45-67890').for(:ssn) }
    end

    context 'custom validations' do
      it 'validates date of birth is not in the future' do
        patient = build(:patient, date_of_birth: 1.day.from_now.to_date)
        expect(patient).not_to be_valid
        expect(patient.errors[:date_of_birth]).to include('cannot be in the future')
      end

      it 'validates age is appropriate for services' do
        patient = build(:patient, date_of_birth: 200.years.ago.to_date)
        expect(patient).not_to be_valid
        expect(patient.errors[:date_of_birth]).to include('patient age exceeds maximum (150 years)')
      end

      context 'emergency contact validation' do
        it 'requires complete emergency contact information when partially provided' do
          patient = build(:patient, 
            emergency_contact_name: 'John Doe',
            emergency_contact_phone: nil,
            emergency_contact_relationship: nil
          )
          expect(patient).not_to be_valid
          expect(patient.errors[:base]).to include('Emergency contact information must be complete (name, phone, and relationship)')
        end

        it 'allows empty emergency contact information' do
          patient = build(:patient,
            emergency_contact_name: nil,
            emergency_contact_phone: nil,
            emergency_contact_relationship: nil
          )
          expect(patient).to be_valid
        end

        it 'allows complete emergency contact information' do
          patient = build(:patient, :with_emergency_contact)
          expect(patient).to be_valid
        end
      end
    end
  end

  describe 'scopes' do
    let!(:active_patient) { create(:patient, active: true) }
    let!(:inactive_patient) { create(:patient, active: false) }
    let!(:male_patient) { create(:patient, gender: 'male') }
    let!(:female_patient) { create(:patient, gender: 'female') }

    describe '.active' do
      it 'returns only active patients' do
        expect(Patient.active).to include(active_patient)
        expect(Patient.active).not_to include(inactive_patient)
      end
    end

    describe '.by_gender' do
      it 'returns patients of specified gender' do
        expect(Patient.by_gender('male')).to include(male_patient)
        expect(Patient.by_gender('male')).not_to include(female_patient)
      end
    end

    describe '.by_age_range' do
      let!(:young_patient) { create(:patient, date_of_birth: 25.years.ago.to_date) }
      let!(:old_patient) { create(:patient, date_of_birth: 65.years.ago.to_date) }

      it 'returns patients within specified age range' do
        patients_30_to_70 = Patient.by_age_range(30, 70)
        expect(patients_30_to_70).to include(old_patient)
        expect(patients_30_to_70).not_to include(young_patient)
      end
    end

    describe '.search_by_name' do
      let!(:john_doe) { create(:patient, first_name: 'John', last_name: 'Doe') }
      let!(:jane_smith) { create(:patient, first_name: 'Jane', last_name: 'Smith') }

      it 'finds patients by first name' do
        results = Patient.search_by_name('John')
        expect(results).to include(john_doe)
        expect(results).not_to include(jane_smith)
      end

      it 'finds patients by last name' do
        results = Patient.search_by_name('Smith')
        expect(results).to include(jane_smith)
        expect(results).not_to include(john_doe)
      end

      it 'is case insensitive' do
        results = Patient.search_by_name('john')
        expect(results).to include(john_doe)
      end
    end
  end

  describe 'instance methods' do
    let(:patient) { create(:patient, :with_complete_demographics) }

    describe '#full_name' do
      it 'returns the full name' do
        patient = create(:patient, 
          first_name: 'John', 
          middle_name: 'William', 
          last_name: 'Doe'
        )
        expect(patient.full_name).to eq('John William Doe')
      end

      it 'handles missing middle name' do
        patient = create(:patient, 
          first_name: 'John', 
          middle_name: nil, 
          last_name: 'Doe'
        )
        expect(patient.full_name).to eq('John Doe')
      end
    end

    describe '#age' do
      it 'calculates age correctly' do
        patient = create(:patient, date_of_birth: 30.years.ago.to_date)
        expect(patient.age).to eq(30)
      end

      it 'handles birthday not yet occurred this year' do
        patient = create(:patient, date_of_birth: 30.years.ago.to_date + 1.day)
        expect(patient.age).to eq(29)
      end

      it 'returns nil for missing date of birth' do
        patient = build(:patient, date_of_birth: nil)
        expect(patient.age).to be_nil
      end
    end

    describe '#age_at_date' do
      let(:patient) { create(:patient, date_of_birth: Date.new(1990, 6, 15)) }

      it 'calculates age at specific date' do
        test_date = Date.new(2020, 6, 15)
        expect(patient.age_at_date(test_date)).to eq(30)
      end

      it 'handles birthday not yet occurred' do
        test_date = Date.new(2020, 6, 14)
        expect(patient.age_at_date(test_date)).to eq(29)
      end
    end

    describe '#primary_address' do
      it 'returns formatted address when complete' do
        patient = create(:patient,
          address_line1: '123 Main St',
          address_line2: 'Apt 4B',
          city: 'New York',
          state: 'NY',
          zip_code: '10001'
        )
        expect(patient.primary_address).to eq('123 Main St, Apt 4B, New York, NY, 10001')
      end

      it 'returns nil when no address' do
        patient = create(:patient, address_line1: nil)
        expect(patient.primary_address).to be_nil
      end
    end

    describe '#formatted_phone_primary' do
      it 'formats 10-digit phone number' do
        patient = create(:patient, phone_primary: '5551234567')
        expect(patient.formatted_phone_primary).to eq('(555) 123-4567')
      end

      it 'returns original for non-10-digit numbers' do
        patient = create(:patient, phone_primary: '+1-555-123-4567')
        expect(patient.formatted_phone_primary).to eq('+1-555-123-4567')
      end
    end

    describe '#masked_ssn' do
      it 'masks SSN showing only last 4 digits' do
        patient = create(:patient, ssn: '123-45-6789')
        expect(patient.masked_ssn).to eq('XXX-XX-6789')
      end

      it 'returns nil for missing SSN' do
        patient = create(:patient, ssn: nil)
        expect(patient.masked_ssn).to be_nil
      end
    end

    describe '#has_complete_contact_info?' do
      it 'returns true when email is present' do
        patient = create(:patient, email: 'test@example.com', phone_primary: nil)
        expect(patient.has_complete_contact_info?).to be true
      end

      it 'returns true when phone is present' do
        patient = create(:patient, email: nil, phone_primary: '555-123-4567')
        expect(patient.has_complete_contact_info?).to be true
      end

      it 'returns false when neither email nor phone is present' do
        patient = create(:patient, email: nil, phone_primary: nil)
        expect(patient.has_complete_contact_info?).to be false
      end
    end

    describe '#has_insurance?' do
      it 'returns true when both provider and policy number are present' do
        patient = create(:patient, :with_insurance)
        expect(patient.has_insurance?).to be true
      end

      it 'returns false when insurance provider is missing' do
        patient = create(:patient, insurance_provider: nil, insurance_policy_number: '12345')
        expect(patient.has_insurance?).to be false
      end

      it 'returns false when policy number is missing' do
        patient = create(:patient, insurance_provider: 'Blue Cross', insurance_policy_number: nil)
        expect(patient.has_insurance?).to be false
      end
    end

    describe '#known_allergies' do
      it 'returns array of allergies when present' do
        patient = create(:patient, allergies: 'penicillin, shellfish, latex')
        expect(patient.known_allergies).to eq(['penicillin', 'shellfish', 'latex'])
      end

      it 'returns empty array when no allergies' do
        patient = create(:patient, allergies: nil)
        expect(patient.known_allergies).to eq([])
      end

      it 'handles empty string' do
        patient = create(:patient, allergies: '')
        expect(patient.known_allergies).to eq([])
      end
    end
  end

  describe 'callbacks' do
    describe 'MRN generation' do
      it 'generates MRN when not provided' do
        patient = build(:patient, medical_record_number: nil)
        patient.save!
        expect(patient.medical_record_number).to match(/\AMRN\w{6}\z/)
      end

      it 'does not override provided MRN' do
        patient = build(:patient, medical_record_number: 'CUSTOM123')
        patient.save!
        expect(patient.medical_record_number).to eq('CUSTOM123')
      end
    end

    describe 'phone number normalization' do
      it 'normalizes phone numbers on save' do
        patient = create(:patient, phone_primary: '(555) 123-4567')
        expect(patient.phone_primary).to eq('555-123-4567')
      end
    end
  end

  describe 'audit logging' do
    it 'creates audit log on patient creation' do
      expect {
        create(:patient)
      }.to change(AuditLog, :count).by(1)
    end

    it 'creates audit log on patient update' do
      patient = create(:patient)
      expect {
        patient.update!(first_name: 'Updated Name')
      }.to change(AuditLog, :count).by(1)
    end
  end

  describe 'FHIR compliance' do
    let(:patient) { create(:patient, :with_complete_demographics) }

    it 'generates FHIR ID when requested' do
      patient.generate_fhir_id
      expect(patient.fhir_id).to match(/\Apatient-[a-f0-9-]{36}\z/)
    end

    it 'converts to FHIR resource' do
      fhir_resource = patient.to_fhir
      expect(fhir_resource).to be_a(Hash)
      expect(fhir_resource[:resourceType]).to eq('Patient')
      expect(fhir_resource[:active]).to eq(patient.active?)
    end
  end

  describe 'deactivation' do
    let(:patient) { create(:patient, active: true) }

    it 'deactivates patient' do
      Current.user = create(:provider)
      patient.deactivate!
      expect(patient).not_to be_active
    end

    it 'creates audit log for deactivation' do
      Current.user = create(:provider)
      expect {
        patient.deactivate!
      }.to change { patient.audit_logs.where(action: 'deactivate').count }.by(1)
    end

    it 'can reactivate patient' do
      Current.user = create(:provider)
      patient.deactivate!
      patient.reactivate!
      expect(patient).to be_active
    end
  end

  describe 'class methods' do
    describe '.search' do
      let!(:john_doe) { create(:patient, first_name: 'John', last_name: 'Doe', medical_record_number: 'MRN123456') }
      let!(:jane_smith) { create(:patient, first_name: 'Jane', last_name: 'Smith', email: 'jane@example.com') }

      it 'searches by name' do
        results = Patient.search('John')
        expect(results).to include(john_doe)
        expect(results).not_to include(jane_smith)
      end

      it 'searches by MRN' do
        results = Patient.search('MRN123456')
        expect(results).to include(john_doe)
        expect(results).not_to include(jane_smith)
      end

      it 'searches by email' do
        results = Patient.search('jane@example.com')
        expect(results).to include(jane_smith)
        expect(results).not_to include(john_doe)
      end

      it 'returns empty result for blank query' do
        results = Patient.search('')
        expect(results).to be_empty
      end
    end

    describe '.generate_mrn' do
      it 'generates unique MRN' do
        mrn1 = Patient.generate_mrn
        mrn2 = Patient.generate_mrn
        expect(mrn1).not_to eq(mrn2)
        expect(mrn1).to match(/\AMRN\w{6}\z/)
      end
    end
  end
end