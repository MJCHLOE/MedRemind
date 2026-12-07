import 'package:flutter/material.dart';
import '../services/theme_controller.dart';
import 'hydration_container_type.dart';

/// Senior-friendly 3-way selector for Glass, Bottled, or Tumbler hydration tracking.
class HydrationContainerSelector extends StatelessWidget {
  final HydrationContainerType selected;
  final ValueChanged<HydrationContainerType> onChanged;
  final bool isDark;
  final AppThemePalette palette;

  const HydrationContainerSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.isDark,
    required this.palette,
  });

  IconData _iconFor(HydrationContainerType type) {
    switch (type) {
      case HydrationContainerType.glass:
        return Icons.water_drop_rounded;
      case HydrationContainerType.bottle:
        return Icons.local_drink_rounded;
      case HydrationContainerType.tumbler:
        return Icons.local_cafe_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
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
            'CONTAINER TYPE:',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: palette.textSecondary(isDark),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: HydrationContainerType.values.map((type) {
              final isSelected = selected == type;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    key: Key('hydration_container_${type.storageKey}'),
                    onTap: () => onChanged(type),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? palette.primary(isDark)
                            : palette.scaffoldBg(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? palette.primary(isDark)
                              : palette.border(isDark),
                          width: 1.8,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconFor(type),
                            size: 22,
                            color: isSelected
                                ? palette.onPrimary(isDark)
                                : palette.primary(isDark),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            type.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                              color: isSelected
                                  ? palette.onPrimary(isDark)
                                  : palette.textPrimary(isDark),
                            ),
                          ),
                        ],
                      ),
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
