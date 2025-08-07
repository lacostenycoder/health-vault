// Core API Response Types
export interface ApiResponse<T = unknown> {
  success: boolean;
  message: string;
  data?: T;
  meta?: PaginationMeta;
  errors?: string[];
}

export interface PaginationMeta {
  current_page: number;
  next_page: number | null;
  prev_page: number | null;
  total_pages: number;
  total_count: number;
}

// Authentication Types
export interface LoginRequest {
  email: string;
  password: string;
}

export interface AuthUser {
  id: number;
  name: string;
  email: string;
  role: ProviderRole;
  department: string;
  can_prescribe: boolean;
}

export interface AuthToken {
  token: string;
  expires_at: number;
}

// Provider Types
export type ProviderRole = 
  | 'physician' 
  | 'nurse_practitioner' 
  | 'physician_assistant' 
  | 'nurse' 
  | 'pharmacist' 
  | 'therapist' 
  | 'administrator' 
  | 'technician';

export interface Provider {
  id: number;
  provider_id: string;
  first_name: string;
  middle_name?: string;
  last_name: string;
  full_name: string;
  display_name: string;
  title?: string;
  credentials?: string;
  role: ProviderRole;
  email: string;
  phone?: string;
  department?: string;
  specialty_list: string[];
  languages_list: string[];
  license_number?: string;
  license_state?: string;
  license_expiry?: string;
  npi_number?: string;
  active: boolean;
  can_prescribe: boolean;
  accepts_new_patients: boolean;
  office_location?: string;
  office_hours?: OfficeHours;
  years_of_experience: number;
  patient_load: number;
  created_at: string;
  updated_at: string;
}

export interface OfficeHours {
  [key: string]: {
    open?: string;
    close?: string;
    closed?: boolean;
  };
}

// Patient Types
export type Gender = 'male' | 'female' | 'other' | 'unknown';
export type MaritalStatus = 'single' | 'married' | 'divorced' | 'widowed' | 'separated';
export type Race = 
  | 'american_indian_alaska_native' 
  | 'asian' 
  | 'black_african_american' 
  | 'native_hawaiian_pacific_islander' 
  | 'white' 
  | 'other';
export type Ethnicity = 'hispanic_latino' | 'not_hispanic_latino';

export interface Patient {
  id: number;
  medical_record_number: string;
  first_name: string;
  middle_name?: string;
  last_name: string;
  full_name: string;
  date_of_birth: string;
  age: number;
  gender: Gender;
  phone_primary?: string;
  phone_secondary?: string;
  formatted_phone?: string;
  email?: string;
  address_line1?: string;
  address_line2?: string;
  city?: string;
  state?: string;
  zip_code?: string;
  country: string;
  primary_address?: string;
  emergency_contact_name?: string;
  emergency_contact_phone?: string;
  emergency_contact_relationship?: string;
  insurance_provider?: string;
  insurance_policy_number?: string;
  insurance_group_number?: string;
  has_insurance: boolean;
  primary_language: string;
  marital_status?: MaritalStatus;
  occupation?: string;
  race?: Race;
  ethnicity?: Ethnicity;
  religion?: string;
  allergies?: string;
  known_allergies: string[];
  medical_history?: string;
  current_medications?: string;
  preferred_provider?: {
    id: number;
    name: string;
    department: string;
  };
  active: boolean;
  has_complete_contact_info: boolean;
  created_at: string;
  updated_at: string;
}

// Encounter Types
export type EncounterType = 
  | 'ambulatory' 
  | 'emergency' 
  | 'inpatient' 
  | 'home_health' 
  | 'virtual' 
  | 'telehealth' 
  | 'urgent_care' 
  | 'preventive' 
  | 'follow_up' 
  | 'consultation';

export type EncounterStatus = 
  | 'planned' 
  | 'arrived' 
  | 'in_progress' 
  | 'on_hold' 
  | 'finished' 
  | 'cancelled' 
  | 'entered_in_error' 
  | 'unknown';

export type Priority = 'routine' | 'urgent' | 'asap' | 'stat';

export interface Encounter {
  id: number;
  encounter_id: string;
  encounter_type: EncounterType;
  status: EncounterStatus;
  priority: Priority;
  start_time?: string;
  end_time?: string;
  duration_minutes?: number;
  duration_formatted?: string;
  location: string;
  department?: string;
  reason_for_visit: string;
  chief_complaint: string;
  history_present_illness?: string;
  review_of_systems?: string;
  assessment?: string;
  plan?: string;
  instructions?: string;
  follow_up_required: boolean;
  follow_up_date?: string;
  diagnosis_codes?: string[];
  procedure_codes?: string[];
  encounter_summary: string;
  is_active: boolean;
  is_completed: boolean;
  soap_complete: boolean;
  patient_age_at_encounter?: number;
  patient?: {
    id: number;
    name: string;
    mrn: string;
    age: number;
  };
  provider?: {
    id: number;
    name: string;
    role: ProviderRole;
    department: string;
  };
  created_at: string;
  updated_at: string;
}

// Observation Types
export type ObservationType = 
  | 'vital_signs' 
  | 'laboratory_result' 
  | 'imaging_result' 
  | 'physical_exam_finding' 
  | 'social_history' 
  | 'procedure_result' 
  | 'assessment_tool' 
  | 'survey_response';

export type ObservationCategory = 
  | 'vital_signs' 
  | 'laboratory' 
  | 'imaging' 
  | 'procedure' 
  | 'social_history' 
  | 'exam' 
  | 'assessment' 
  | 'survey';

export type ObservationStatus = 
  | 'registered' 
  | 'preliminary' 
  | 'final' 
  | 'amended' 
  | 'corrected' 
  | 'cancelled' 
  | 'entered_in_error' 
  | 'unknown';

export interface Observation {
  id: number;
  observation_id: string;
  observation_type: ObservationType;
  category: ObservationCategory;
  code: string;
  code_system: string;
  display_name: string;
  value_type: 'quantity' | 'string' | 'boolean' | 'datetime';
  value_quantity?: number;
  value_string?: string;
  value_boolean?: boolean;
  value_datetime?: string;
  display_value: string;
  unit?: string;
  reference_range_low?: number;
  reference_range_high?: number;
  reference_range_display: string;
  interpretation?: string;
  status: ObservationStatus;
  effective_datetime: string;
  critical: boolean;
  abnormal: boolean;
  is_within_reference_range?: boolean;
  clinical_significance: string;
  patient?: {
    id: number;
    name: string;
    mrn: string;
  };
  provider?: {
    id: number;
    name: string;
    role: ProviderRole;
  };
  encounter?: {
    id: number;
    encounter_id: string;
    date: string;
  };
  created_at: string;
  updated_at: string;
}

// Appointment Types
export type AppointmentType = 
  | 'consultation' 
  | 'follow_up' 
  | 'new_patient' 
  | 'annual_physical' 
  | 'emergency' 
  | 'preventive_care' 
  | 'procedure' 
  | 'lab_work' 
  | 'imaging' 
  | 'telehealth' 
  | 'urgent' 
  | 'vaccination' 
  | 'therapy' 
  | 'routine_visit';

export type AppointmentStatus = 
  | 'scheduled' 
  | 'confirmed' 
  | 'arrived' 
  | 'in_progress' 
  | 'completed' 
  | 'cancelled' 
  | 'no_show' 
  | 'rescheduled' 
  | 'entered_in_error';

export interface Appointment {
  id: number;
  appointment_id: string;
  appointment_type: AppointmentType;
  status: AppointmentStatus;
  priority: Priority;
  scheduled_at: string;
  duration_minutes: number;
  duration_formatted: string;
  end_time: string;
  location: string;
  room_number?: string;
  reason: string;
  notes?: string;
  patient_instructions?: string;
  preparation_required?: string;
  telehealth: boolean;
  meeting_url?: string;
  check_in_time?: string;
  check_out_time?: string;
  wait_time_minutes?: number;
  wait_time_formatted?: string;
  appointment_summary: string;
  is_upcoming: boolean;
  is_today: boolean;
  time_until_appointment?: string;
  can_be_cancelled: boolean;
  can_be_rescheduled: boolean;
  patient?: {
    id: number;
    name: string;
    mrn: string;
    phone: string;
  };
  provider?: {
    id: number;
    name: string;
    role: ProviderRole;
    department: string;
  };
  created_at: string;
  updated_at: string;
}

// Search and Filter Types
export interface SearchFilters {
  search?: string;
  page?: number;
  per_page?: number;
  start_date?: string;
  end_date?: string;
  [key: string]: string | number | boolean | undefined;
}

export interface PatientFilters extends SearchFilters {
  provider_id?: number;
  gender?: Gender;
  active?: boolean;
  min_age?: number;
  max_age?: number;
}

export interface EncounterFilters extends SearchFilters {
  patient_id?: number;
  provider_id?: number;
  encounter_type?: EncounterType;
  status?: EncounterStatus;
  today?: boolean;
  this_week?: boolean;
  follow_up_required?: boolean;
}

export interface AppointmentFilters extends SearchFilters {
  patient_id?: number;
  provider_id?: number;
  status?: AppointmentStatus;
  appointment_type?: AppointmentType;
  today?: boolean;
  this_week?: boolean;
  upcoming?: boolean;
  telehealth?: boolean;
  date?: string;
}

// Form Types
export interface PatientFormData {
  first_name: string;
  middle_name?: string;
  last_name: string;
  date_of_birth: string;
  gender: Gender;
  phone_primary?: string;
  phone_secondary?: string;
  email?: string;
  address_line1?: string;
  address_line2?: string;
  city?: string;
  state?: string;
  zip_code?: string;
  emergency_contact_name?: string;
  emergency_contact_phone?: string;
  emergency_contact_relationship?: string;
  insurance_provider?: string;
  insurance_policy_number?: string;
  insurance_group_number?: string;
  primary_language?: string;
  marital_status?: MaritalStatus;
  occupation?: string;
  race?: Race;
  ethnicity?: Ethnicity;
  allergies?: string;
  medical_history?: string;
  current_medications?: string;
  preferred_provider_id?: number;
}

export interface AppointmentFormData {
  patient_id: number;
  provider_id?: number;
  appointment_type: AppointmentType;
  priority?: Priority;
  scheduled_at: string;
  duration_minutes?: number;
  location: string;
  room_number?: string;
  reason: string;
  notes?: string;
  patient_instructions?: string;
  preparation_required?: string;
  telehealth?: boolean;
}

// UI State Types
export interface LoadingState {
  isLoading: boolean;
  error: string | null;
}

export interface TableColumn<T> {
  key: keyof T;
  label: string;
  sortable?: boolean;
  width?: string;
  render?: (value: any, record: T) => React.ReactNode;
}

export interface SelectOption {
  value: string | number;
  label: string;
  disabled?: boolean;
}

// Clinical Decision Support Types
export interface ClinicalAlert {
  type: 'drug_interaction' | 'drug_allergy' | 'critical_lab' | 'vital_alert';
  level: 'info' | 'warning' | 'critical';
  title: string;
  message: string;
  requires_action: boolean;
  timestamp: string;
}

// Audit Types
export interface AuditLog {
  id: number;
  action: string;
  user_name: string;
  details: Record<string, any>;
  ip_address?: string;
  created_at: string;
}