/// Formats a milliliter volume into a clean, senior-friendly string.
/// Volumes under 1000 ml display as `ml` (e.g. `500 ml`);
/// volumes 1000 ml and above display in liters (e.g. `1 L`, `1.5 L`, `2.75 L`).
String formatHydrationVolume(int ml) {
  if (ml < 1000) {
    return '$ml ml';
  }
  final liters = ml / 1000.0;
  String formatted = liters.toStringAsFixed(2);
  while (formatted.contains('.') && formatted.endsWith('0')) {
    formatted = formatted.substring(0, formatted.length - 1);
  }
  if (formatted.endsWith('.')) {
    formatted = formatted.substring(0, formatted.length - 1);
  }
  return '$formatted L';
}
