/// Calculates the number of container units corresponding to [totalMl]
/// given a single container capacity of [unitMl].
double calculateHydrationUnits(int totalMl, int unitMl) {
  if (unitMl <= 0) return 0;
  return totalMl / unitMl;
}

/// Formats a fractional container count cleanly: whole numbers omit decimals
/// (e.g., `2`), while fractional values show 1 decimal place (e.g., `1.5`).
String formatHydrationUnits(double units) {
  final rounded = units.roundToDouble();
  if ((units - rounded).abs() < 0.05) {
    return '${rounded.toInt()}';
  }
  return units.toStringAsFixed(1);
}
