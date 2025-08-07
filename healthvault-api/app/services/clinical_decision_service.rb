# frozen_string_literal: true

class ClinicalDecisionService
  attr_reader :resource, :patient, :alerts

  def initialize(resource)
    @resource = resource
    @patient = extract_patient(resource)
    @alerts = []
  end

  # Main method to evaluate clinical decision support rules
  def evaluate_all_rules
    return [] unless patient

    check_drug_interactions if resource.is_a?(Medication)
    check_drug_allergies if resource.is_a?(Medication)
    check_lab_alerts if resource.is_a?(Observation)
    check_vital_alerts if resource.is_a?(Observation) && resource.category == 'vital_signs'
    check_age_appropriate_dosing if resource.is_a?(Medication)
    check_pregnancy_warnings if resource.is_a?(Medication) && patient_is_pregnant?
    check_renal_dosing_adjustments if resource.is_a?(Medication)
    check_duplicate_therapy if resource.is_a?(Medication)

    alerts
  end

  def check_drug_interactions
    return unless resource.is_a?(Medication) && resource.status == 'active'

    current_medications = patient.active_medications.where.not(id: resource.id)
    
    current_medications.each do |current_med|
      interaction = find_drug_interaction(resource, current_med)
      next unless interaction

      alert_level = interaction_severity_to_alert_level(interaction.severity)
      
      alerts << {
        type: 'drug_interaction',
        level: alert_level,
        title: "Drug Interaction Alert",
        message: build_interaction_message(resource, current_med, interaction),
        medication_1: resource.medication_name,
        medication_2: current_med.medication_name,
        severity: interaction.severity,
        clinical_management: interaction.clinical_management,
        contraindicated: interaction.contraindicated,
        requires_action: interaction.clinical_action_required?,
        timestamp: Time.current
      }
    end
  end

  def check_drug_allergies
    return unless resource.is_a?(Medication)
    return if patient.allergies.blank?

    patient_allergies = patient.known_allergies.map(&:downcase)
    medication_components = extract_medication_components(resource)

    allergic_components = medication_components.select do |component|
      patient_allergies.any? { |allergy| component.downcase.include?(allergy) }
    end

    return if allergic_components.empty?

    alerts << {
      type: 'drug_allergy',
      level: 'critical',
      title: "Allergy Alert",
      message: "Patient is allergic to: #{allergic_components.join(', ')}",
      medication: resource.medication_name,
      allergies: allergic_components,
      patient_allergies: patient_allergies,
      requires_action: true,
      contraindicated: true,
      timestamp: Time.current
    }
  end

  def check_lab_alerts
    return unless resource.is_a?(Observation) && resource.category == 'laboratory'

    if resource.critical?
      alerts << {
        type: 'critical_lab',
        level: 'critical',
        title: "Critical Lab Value",
        message: "#{resource.display_name}: #{resource.display_value}",
        test_name: resource.display_name,
        value: resource.display_value,
        reference_range: resource.reference_range_display,
        requires_action: true,
        timestamp: Time.current
      }
    elsif resource.abnormal?
      # Check for specific lab value rules
      check_specific_lab_rules(resource)
    end
  end

  def check_vital_alerts
    return unless resource.is_a?(Observation) && resource.category == 'vital_signs'

    vital_rules = {
      '8480-6' => { # Systolic BP
        critical_high: 180,
        critical_low: 90,
        abnormal_high: 140,
        abnormal_low: 100
      },
      '8462-4' => { # Diastolic BP
        critical_high: 110,
        critical_low: 60,
        abnormal_high: 90,
        abnormal_low: 65
      },
      '8867-4' => { # Heart Rate
        critical_high: 120,
        critical_low: 50,
        abnormal_high: 100,
        abnormal_low: 60
      },
      '8310-5' => { # Body Temperature (Celsius)
        critical_high: 39.0,
        critical_low: 35.0,
        abnormal_high: 38.3,
        abnormal_low: 35.5
      },
      '59408-5' => { # Oxygen Saturation
        critical_low: 88,
        abnormal_low: 92
      }
    }

    rule = vital_rules[resource.code]
    return unless rule && resource.numeric_value

    value = resource.numeric_value
    alert_level = nil
    message_type = nil

    if rule[:critical_high] && value >= rule[:critical_high]
      alert_level = 'critical'
      message_type = 'critically high'
    elsif rule[:critical_low] && value <= rule[:critical_low]
      alert_level = 'critical'
      message_type = 'critically low'
    elsif rule[:abnormal_high] && value >= rule[:abnormal_high]
      alert_level = 'warning'
      message_type = 'elevated'
    elsif rule[:abnormal_low] && value <= rule[:abnormal_low]
      alert_level = 'warning'
      message_type = 'low'
    end

    if alert_level
      alerts << {
        type: 'vital_alert',
        level: alert_level,
        title: "#{resource.display_name} Alert",
        message: "#{resource.display_name} is #{message_type}: #{resource.display_value}",
        vital_sign: resource.display_name,
        value: resource.display_value,
        status: message_type,
        requires_action: alert_level == 'critical',
        timestamp: Time.current
      }
    end
  end

  def check_age_appropriate_dosing
    return unless resource.is_a?(Medication) && patient.age

    age_specific_rules = {
      'aspirin' => {
        contraindicated_under: 18,
        reason: 'Risk of Reye\'s syndrome in children'
      },
      'metformin' => {
        contraindicated_over: 80,
        reason: 'Increased risk of lactic acidosis in elderly'
      },
      'digoxin' => {
        dose_adjustment_over: 65,
        reason: 'Reduced clearance in elderly patients'
      }
    }

    medication_name = resource.medication_name.downcase
    
    age_specific_rules.each do |drug_name, rule|
      next unless medication_name.include?(drug_name)

      if rule[:contraindicated_under] && patient.age < rule[:contraindicated_under]
        alerts << {
          type: 'age_contraindication',
          level: 'critical',
          title: "Age-Related Contraindication",
          message: "#{resource.medication_name} not recommended for patients under #{rule[:contraindicated_under]} years",
          medication: resource.medication_name,
          patient_age: patient.age,
          reason: rule[:reason],
          requires_action: true,
          timestamp: Time.current
        }
      elsif rule[:contraindicated_over] && patient.age > rule[:contraindicated_over]
        alerts << {
          type: 'age_contraindication',
          level: 'critical',
          title: "Age-Related Contraindication",
          message: "#{resource.medication_name} not recommended for patients over #{rule[:contraindicated_over]} years",
          medication: resource.medication_name,
          patient_age: patient.age,
          reason: rule[:reason],
          requires_action: true,
          timestamp: Time.current
        }
      elsif rule[:dose_adjustment_over] && patient.age > rule[:dose_adjustment_over]
        alerts << {
          type: 'age_dose_adjustment',
          level: 'warning',
          title: "Age-Related Dose Adjustment",
          message: "Consider dose adjustment for #{resource.medication_name} in patients over #{rule[:dose_adjustment_over]}",
          medication: resource.medication_name,
          patient_age: patient.age,
          reason: rule[:reason],
          requires_action: false,
          timestamp: Time.current
        }
      end
    end
  end

  def check_pregnancy_warnings
    return unless resource.is_a?(Medication) && resource.pregnancy_category.present?

    if resource.pregnancy_category.in?(%w[D X])
      severity = resource.pregnancy_category == 'X' ? 'critical' : 'warning'
      
      alerts << {
        type: 'pregnancy_warning',
        level: severity,
        title: "Pregnancy Category #{resource.pregnancy_category} Warning",
        message: "#{resource.medication_name} is category #{resource.pregnancy_category} - #{pregnancy_category_description(resource.pregnancy_category)}",
        medication: resource.medication_name,
        pregnancy_category: resource.pregnancy_category,
        requires_action: severity == 'critical',
        contraindicated: resource.pregnancy_category == 'X',
        timestamp: Time.current
      }
    end
  end

  def check_renal_dosing_adjustments
    return unless resource.is_a?(Medication)

    # Get most recent creatinine value
    latest_creatinine = patient.observations
                              .where(code: '2160-0') # Serum creatinine LOINC code
                              .final
                              .order(effective_datetime: :desc)
                              .first

    return unless latest_creatinine&.numeric_value

    creatinine_value = latest_creatinine.numeric_value
    
    # Simplified Cockcroft-Gault equation for CrCl estimation
    creatinine_clearance = estimate_creatinine_clearance(creatinine_value)

    renal_adjustment_drugs = {
      'metformin' => { threshold: 30, action: 'contraindicated' },
      'digoxin' => { threshold: 50, action: 'dose_reduction' },
      'gabapentin' => { threshold: 60, action: 'dose_reduction' },
      'allopurinol' => { threshold: 60, action: 'dose_reduction' }
    }

    medication_name = resource.medication_name.downcase
    
    renal_adjustment_drugs.each do |drug_name, rule|
      next unless medication_name.include?(drug_name)
      next if creatinine_clearance > rule[:threshold]

      alert_level = rule[:action] == 'contraindicated' ? 'critical' : 'warning'
      
      alerts << {
        type: 'renal_adjustment',
        level: alert_level,
        title: "Renal Dosing Adjustment Required",
        message: "#{resource.medication_name} requires #{rule[:action]} (CrCl: #{creatinine_clearance.round(1)} mL/min)",
        medication: resource.medication_name,
        creatinine_clearance: creatinine_clearance.round(1),
        threshold: rule[:threshold],
        action: rule[:action],
        requires_action: true,
        timestamp: Time.current
      }
    end
  end

  def check_duplicate_therapy
    return unless resource.is_a?(Medication) && resource.status == 'active'

    # Check for therapeutic duplicates
    therapeutic_classes = {
      'ace_inhibitors' => %w[lisinopril enalapril captopril],
      'beta_blockers' => %w[metoprolol propranolol atenolol],
      'statins' => %w[atorvastatin simvastatin lovastatin],
      'nsaids' => %w[ibuprofen naproxen diclofenac],
      'ppis' => %w[omeprazole lansoprazole pantoprazole]
    }

    current_med_name = resource.medication_name.downcase
    current_class = nil

    therapeutic_classes.each do |class_name, medications|
      if medications.any? { |med| current_med_name.include?(med) }
        current_class = class_name
        break
      end
    end

    return unless current_class

    # Look for other medications in the same class
    duplicate_medications = patient.active_medications
                                  .where.not(id: resource.id)
                                  .select do |med|
      therapeutic_classes[current_class].any? do |class_med|
        med.medication_name.downcase.include?(class_med)
      end
    end

    duplicate_medications.each do |duplicate|
      alerts << {
        type: 'duplicate_therapy',
        level: 'warning',
        title: "Duplicate Therapy Alert",
        message: "Patient is prescribed multiple #{current_class.humanize.downcase}: #{resource.medication_name} and #{duplicate.medication_name}",
        medication_1: resource.medication_name,
        medication_2: duplicate.medication_name,
        therapeutic_class: current_class.humanize,
        requires_action: false,
        timestamp: Time.current
      }
    end
  end

  private

  def extract_patient(resource)
    case resource
    when Patient then resource
    when Medication, Observation, Encounter, Appointment then resource.patient
    else nil
    end
  end

  def find_drug_interaction(medication1, medication2)
    # In a real implementation, this would query a drug interaction database
    # For now, we'll simulate with a simple lookup
    MedicationInteraction.where(
      medication_id: [medication1.id, medication2.id],
      interacting_medication_id: [medication1.id, medication2.id]
    ).where.not(
      'medication_id = interacting_medication_id'
    ).first
  end

  def interaction_severity_to_alert_level(severity)
    case severity
    when 'contraindicated' then 'critical'
    when 'major' then 'critical'
    when 'moderate' then 'warning'
    when 'minor' then 'info'
    else 'info'
    end
  end

  def build_interaction_message(med1, med2, interaction)
    "#{interaction.severity.upcase} interaction between #{med1.medication_name} and #{med2.medication_name}. #{interaction.description}"
  end

  def extract_medication_components(medication)
    # Simplified extraction - in practice, this would use a comprehensive drug database
    components = [medication.medication_name, medication.generic_name].compact
    
    # Add common components for known medications
    if medication.generic_name&.downcase&.include?('penicillin')
      components << 'penicillin'
    elsif medication.generic_name&.downcase&.include?('sulfa')
      components << 'sulfonamide'
    end

    components
  end

  def check_specific_lab_rules(observation)
    lab_specific_rules = {
      '2160-0' => { # Serum creatinine
        abnormal_threshold: 1.5,
        message: 'Elevated creatinine may indicate kidney dysfunction'
      },
      '33747-0' => { # Hemoglobin
        low_threshold: 10.0,
        message: 'Low hemoglobin indicates anemia'
      },
      '2823-3' => { # Potassium
        high_threshold: 5.0,
        low_threshold: 3.5,
        message: 'Abnormal potassium levels can affect cardiac function'
      }
    }

    rule = lab_specific_rules[observation.code]
    return unless rule && observation.numeric_value

    value = observation.numeric_value
    alert_triggered = false

    if rule[:abnormal_threshold] && value > rule[:abnormal_threshold]
      alert_triggered = true
    elsif rule[:high_threshold] && value > rule[:high_threshold]
      alert_triggered = true
    elsif rule[:low_threshold] && value < rule[:low_threshold]
      alert_triggered = true
    end

    if alert_triggered
      alerts << {
        type: 'lab_alert',
        level: 'warning',
        title: "Abnormal Lab Result",
        message: "#{observation.display_name}: #{observation.display_value}. #{rule[:message]}",
        test_name: observation.display_name,
        value: observation.display_value,
        clinical_note: rule[:message],
        requires_action: false,
        timestamp: Time.current
      }
    end
  end

  def patient_is_pregnant?
    # Simple heuristic - in practice, this would check for pregnancy diagnosis codes
    # or specific pregnancy-related observations
    return false unless patient.gender == 'female'
    return false unless patient.age.between?(15, 50)

    # Check for recent pregnancy-related observations or diagnoses
    pregnancy_codes = %w[33747-0 11612-9] # Placeholder codes
    patient.observations
           .where(code: pregnancy_codes)
           .where('effective_datetime > ?', 9.months.ago)
           .exists?
  end

  def estimate_creatinine_clearance(creatinine_mg_dl)
    # Simplified Cockcroft-Gault equation
    # CrCl = ((140 - age) * weight) / (72 * serum_creatinine)
    # Multiply by 0.85 for females
    
    return nil unless patient.age

    # Use estimated weight if not available (70 kg default)
    weight_kg = 70 # In practice, get from recent weight observation
    
    creatinine_clearance = ((140 - patient.age) * weight_kg) / (72 * creatinine_mg_dl)
    creatinine_clearance *= 0.85 if patient.gender == 'female'
    
    creatinine_clearance
  end

  def pregnancy_category_description(category)
    descriptions = {
      'A' => 'No risk in controlled studies',
      'B' => 'No risk in animal studies',
      'C' => 'Risk cannot be ruled out',
      'D' => 'Positive evidence of risk',
      'X' => 'Contraindicated in pregnancy'
    }
    descriptions[category] || 'Unknown risk'
  end
end