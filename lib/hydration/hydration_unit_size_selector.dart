import 'package:flutter/material.dart';
import '../services/theme_controller.dart';
import 'format_hydration_volume.dart';
import 'hydration_container_type.dart';

/// Displays selectable daily glass goals (8, 11, 12) when in Glass mode,
/// or container unit sizes when in Bottled or Tumbler mode.
class HydrationUnitSizeSelector extends StatelessWidget {
  final HydrationContainerType containerType;
  final int targetGlasses;
  final int bottleSizeMl;
  final int tumblerSizeMl;
  final ValueChanged<int> onTargetGlassesChanged;
  final ValueChanged<int> onBottleSizeChanged;
  final ValueChanged<int> onTumblerSizeChanged;
  final bool isDark;
  final AppThemePalette palette;

  const HydrationUnitSizeSelector({
    super.key,
    required this.containerType,
    required this.targetGlasses,
    required this.bottleSizeMl,
    required this.tumblerSizeMl,
    required this.onTargetGlassesChanged,
    required this.onBottleSizeChanged,
    required this.onTumblerSizeChanged,
    required this.isDark,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final String headerText;
    final List<int> options;
    final int activeValue;
    final ValueChanged<int> onSelect;

    switch (containerType) {
      case HydrationContainerType.glass:
        headerText = 'DAILY GLASS GOAL (250 ML EACH):';
        options = kGlassTargetOptions;
        activeValue = targetGlasses;
        onSelect = onTargetGlassesChanged;
        break;
      case HydrationContainerType.bottle:
        headerText = 'BOTTLE UNIT SIZE:';
        options = kBottleSizeOptionsMl;
        activeValue = bottleSizeMl;
        onSelect = onBottleSizeChanged;
        break;
      case HydrationContainerType.tumbler:
        headerText = 'TUMBLER UNIT SIZE:';
        options = kTumblerSizeOptionsMl;
        activeValue = tumblerSizeMl;
        onSelect = onTumblerSizeChanged;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surfaceCard(isDark),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border(isDark), width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            headerText,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: palette.textSecondary(isDark),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((val) {
              final isSelected = val == activeValue;
              final String label = containerType == HydrationContainerType.glass
                  ? '$val Glasses (${formatHydrationVolume(val * kGlassSizeMl)})'
                  : formatHydrationVolume(val);
              return InkWell(
                key: Key('hydration_option_${containerType.storageKey}_$val'),
                onTap: () => onSelect(val),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? palette.primary(isDark)
                        : palette.scaffoldBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? palette.primary(isDark)
                          : palette.border(isDark),
                      width: 1.6,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isSelected
                          ? palette.onPrimary(isDark)
                          : palette.textPrimary(isDark),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
