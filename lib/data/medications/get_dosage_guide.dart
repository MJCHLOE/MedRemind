import '../maintenance_medications.dart';

/// Returns clinical dosage recommendations, purpose, and administration guidance
/// for any entered medication.
String? getDosageGuide(String drugName) {
  final lower = drugName.toLowerCase().trim();
  if (lower.isEmpty) return null;

  // 1. Direct match with presets
  for (final preset in commonMaintenanceMedications) {
    final firstWord = preset.name.toLowerCase().split(' ').first;
    if (lower.contains(firstWord)) {
      return 'PURPOSE: ${preset.purpose}\n${preset.recommendedDosageGuide}';
    }
  }

  // 2. Direct match with extended library
  for (final item in extendedMedicineLibrary) {
    final firstWord = item.name.toLowerCase().split(' ').first;
    if (lower.contains(firstWord)) {
      final purposeText = item.purpose ?? item.subtitle ?? 'General medication';
      final doseText = item.defaultDosage ?? 'As prescribed';
      final instrText =
          item.defaultInstructions ?? 'Follow your doctor or pharmacist instructions.';
      return 'PURPOSE: $purposeText\nDOSAGE GUIDE:\n• Typical dose: $doseText\n• $instrText';
    }
  }

  // 3. Fallback clinical guides
  if (lower.contains('insulin')) {
    return 'PURPOSE: For lowering and controlling blood sugar in diabetes\n🔴 HIGH-ALERT DOSAGE GUIDE:\n• Typical basal starting dose: 10 Units (0.1–0.2 units/kg) subcutaneously once daily at bedtime.\n• Measure units with an insulin syringe (never confuse units with mL).\n• Check blood glucose before injection. Always keep fast-acting sugar or glucagon on hand.';
  } else if (lower.contains('warfarin') || lower.contains('coumadin')) {
    return 'PURPOSE: For preventing dangerous blood clots and strokes\n🔴 HIGH-ALERT DOSAGE GUIDE:\n• Initial dose: 2–5 mg once daily, adjusted based on target INR 2.0–3.0.\n• Take at the exact same hour every evening. Never take extra doses.';
  } else if (lower.contains('benadryl') || lower.contains('diphenhydramine')) {
    return 'PURPOSE: For allergy symptoms, itching, sneezing, and short-term sleep aid\nDOSAGE GUIDE:\n• Adults: 25–50 mg every 1 day (or every 4–6 hours as needed).\n• Maximum daily limit: 300 mg in 24 hours. Causes severe drowsiness.';
  } else if (lower.contains('eye drop') || lower.contains('drops')) {
    return 'PURPOSE: For eye lubrication, pressure control, or localized drop treatment\nDOSAGE GUIDE:\n• Instill 1–2 drops into affected eye(s) as prescribed. Press inner tear duct for 1 minute to avoid systemic absorption.';
  } else if (lower.contains('patch')) {
    return 'PURPOSE: For steady transdermal medication delivery through the skin\nDOSAGE GUIDE:\n• Apply 1 patch daily to clean, dry, non-hairy skin. Rotate application sites to avoid irritation.';
  } else if (lower.contains('injection')) {
    return 'PURPOSE: For targeted injectable medication therapy\nDOSAGE GUIDE:\n• Subcutaneous injection: Rotate injection sites regularly. Always verify dosage units before administering.';
  }

  return null;
}
