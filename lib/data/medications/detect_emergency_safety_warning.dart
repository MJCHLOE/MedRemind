import '../maintenance_medications.dart';

/// Automatically detects if a medication name corresponds to a high-risk medication
/// and returns the appropriate emergency clinical overdose safety warning.
String? detectEmergencySafetyWarning(String drugName) {
  final lower = drugName.toLowerCase().trim();
  if (lower.isEmpty) return null;

  // 1. Direct match with maintenance presets
  for (final preset in commonMaintenanceMedications) {
    if (preset.isHighRisk && preset.emergencySafetyInfo != null) {
      if (lower.contains(preset.name.toLowerCase().split(' ').first)) {
        return preset.emergencySafetyInfo;
      }
    }
  }

  // 2. Keyword based clinical overdose detection
  if (lower.contains('painkiller') ||
      lower.contains('painkillers') ||
      lower.contains('tramadol') ||
      lower.contains('oxycodone') ||
      lower.contains('hydrocodone') ||
      lower.contains('morphine') ||
      lower.contains('codeine') ||
      lower.contains('fentanyl') ||
      lower.contains('methadone')) {
    return 'STRICT OVERDOSE WARNING: High risk of severe respiratory depression, coma, addiction, and fatal overdose. Strictly adhere to schedule. Never take extra doses.';
  } else if (lower.contains('warfarin') || lower.contains('coumadin')) {
    return 'HIGH OVERDOSE BLEEDING RISK: Narrow therapeutic index. Risk of severe internal hemorrhage. Seek emergency care immediately if double-dosed.';
  } else if (lower.contains('digoxin')) {
    return 'CRITICAL TOXICITY RISK: Narrow therapeutic window. Overdose causes lethal cardiac arrhythmias, nausea, vomiting, and visual halos.';
  } else if (lower.contains('insulin')) {
    return 'CRITICAL HYPOGLYCEMIA RISK: Overdose causes life-threatening hypoglycemia, loss of consciousness, and seizures. Measure blood glucose before administering.';
  } else if (lower.contains('lithium')) {
    return 'NARROW THERAPEUTIC INDEX: Overdose leads to tremor, ataxia, renal impairment, and acute lithium toxicity.';
  } else if (lower.contains('lovenox') || lower.contains('enoxaparin')) {
    return 'HIGH BLEEDING ALERT: Overdose causes life-threatening hemorrhage and internal bleeding.';
  }

  return null;
}
