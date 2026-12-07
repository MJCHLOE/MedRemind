import '../maintenance_medications.dart';

/// Returns live, real-time predictive medicine suggestions as the user types.
/// Prioritizes exact prefix matches, followed by substring matches across name and therapeutic class.
List<MedicineSuggestion> getLiveMedicineSuggestions(String rawQuery, {int limit = 6}) {
  final query = rawQuery.trim().toLowerCase();
  if (query.isEmpty) return const [];

  final List<MedicineSuggestion> prefixMatches = [];
  final List<MedicineSuggestion> containsMatches = [];
  final Set<String> seen = {};

  void addIfMatches(MedicineSuggestion s) {
    final lowerName = s.name.toLowerCase();
    if (seen.contains(lowerName)) return;

    if (lowerName.startsWith(query)) {
      seen.add(lowerName);
      prefixMatches.add(s);
    } else if (lowerName.contains(query) ||
        (s.subtitle != null && s.subtitle!.toLowerCase().contains(query))) {
      seen.add(lowerName);
      containsMatches.add(s);
    }
  }

  // 1. Search common maintenance presets first
  for (final preset in commonMaintenanceMedications) {
    addIfMatches(
      MedicineSuggestion(
        name: preset.name,
        category: preset.category,
        defaultDosage: preset.defaultDosage,
        defaultInstructions: preset.defaultInstructions,
        isHighRisk: preset.isHighRisk,
        emergencySafetyInfo: preset.emergencySafetyInfo,
        defaultSchedule: preset.defaultSchedule,
        subtitle: preset.therapeuticClass,
        purpose: preset.purpose,
      ),
    );
  }

  // 2. Search extended clinical library
  for (final extra in extendedMedicineLibrary) {
    addIfMatches(extra);
  }

  final combined = [...prefixMatches, ...containsMatches];
  if (combined.length > limit) {
    return combined.sublist(0, limit);
  }
  return combined;
}
