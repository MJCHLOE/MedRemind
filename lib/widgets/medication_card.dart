import 'package:flutter/material.dart';
import '../models/medication.dart';
import '../services/theme_controller.dart';

/// Medication Card designed around Gestalt principles:
/// - Law of Common Region: distinct enclosed card with clean padding & contrast.
/// - Law of Proximity: icon, name, dosage, schedule time, and remaining chip
///   grouped on the left; primary MARK TAKEN action + 3-dot menu on the right.
/// - Progressive Disclosure: long instructions remain hidden unless tapped.
class MedicationCard extends StatefulWidget {
  final Medication medication;
  final VoidCallback onToggleTaken;
  final VoidCallback? onEdit;
  final VoidCallback? onSnooze;
  final VoidCallback? onSkipToday;
  final VoidCallback? onDelete;

  const MedicationCard({
    super.key,
    required this.medication,
    required this.onToggleTaken,
    this.onEdit,
    this.onSnooze,
    this.onSkipToday,
    this.onDelete,
  });

  @override
  State<MedicationCard> createState() => _MedicationCardState();
}

class _MedicationCardState extends State<MedicationCard> {
  bool _isWarningExpanded = false;
  bool _isInstructionsExpanded = false;

  IconData _getMedicineIcon(Medication med) {
    final cat = med.category.toLowerCase();
    final combined = '${med.name} ${med.dosage} $cat'.toLowerCase();
    if (cat.contains('injection') ||
        combined.contains('injection') ||
        combined.contains('insulin') ||
        combined.contains('unit')) {
      return Icons.vaccines_rounded;
    }
    if (cat.contains('patch') || combined.contains('patch')) {
      return Icons.healing_rounded;
    }
    if (cat.contains('drop') ||
        combined.contains('drop') ||
        combined.contains('drops')) {
      return Icons.water_drop_rounded;
    }
    return Icons.medication_rounded;
  }

  /// Computes the next-dose label for completed cards.
  String _buildNextDoseLabel(Medication med) {
    if (med.isCourseFinished) {
      return 'Course Finished';
    }

    final raw = med.scheduledTime.trim();
    final lower = raw.toLowerCase();

    if (lower.contains('every') && lower.contains('hour')) {
      final match = RegExp(r'(\d+)').firstMatch(lower);
      final hours = match != null ? int.parse(match.group(1)!) : 8;
      final now = DateTime.now();
      final nextDt = now.add(Duration(hours: hours));
      final hour12 = nextDt.hour % 12 == 0 ? 12 : nextDt.hour % 12;
      final minute = nextDt.minute.toString().padLeft(2, '0');
      final period = nextDt.hour >= 12 ? 'PM' : 'AM';
      final isTomorrow = nextDt.year != now.year ||
          nextDt.month != now.month ||
          nextDt.day != now.day;
      return isTomorrow
          ? 'Next: Tomorrow $hour12:$minute $period'
          : 'Next: $hour12:$minute $period';
    }

    // Extract time inside "Every 1 Day (8:00 AM)" or standalone "8:00 AM"
    final timeMatch =
        RegExp(r'(\d{1,2}:\d{2}\s*(?:AM|PM))', caseSensitive: false)
            .firstMatch(raw);
    final clockTime = timeMatch != null ? timeMatch.group(1)!.trim() : raw;
    return 'Next: Tomorrow $clockTime';
  }

  @override
  Widget build(BuildContext context) {
    final medication = widget.medication;
    final isHighRisk = medication.isHighRisk;
    final isCourseFinished = medication.isCourseFinished;
    final isCompleted = medication.isTaken || isCourseFinished;
    final medicineIcon = _getMedicineIcon(medication);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    final Color borderColor = isHighRisk && !isCompleted
        ? const Color(0xFFDC244B)
        : (isCompleted ? const Color(0xFF50B99B) : palette.border(isDark));

    final cardContent = Card(
      elevation: isCompleted ? 0.5 : 2.5,
      shadowColor: Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
      color: palette.surfaceCard(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: borderColor,
          width: isHighRisk && !isCompleted ? 2.0 : 1.4,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: medication.instructions.trim().isNotEmpty
            ? () => setState(
                () => _isInstructionsExpanded = !_isInstructionsExpanded)
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Distinct high-risk warning strip inside the card when drug matches strict list
            if (isHighRisk) _buildHighRiskStrip(),

            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left pill icon
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isHighRisk && !isCompleted
                                ? const Color(0xFFFEE2E2)
                                : (isCompleted
                                    ? const Color(0xFFE5F6F0)
                                    : palette.accentSoft(isDark)),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isHighRisk && !isCompleted
                                  ? const Color(0xFFDC244B)
                                  : (isCompleted
                                      ? const Color(0xFF50B99B)
                                      : palette.primary(isDark)),
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            isCompleted
                                ? Icons.check_circle_rounded
                                : medicineIcon,
                            size: 21,
                            color: isHighRisk && !isCompleted
                                ? const Color(0xFFDC244B)
                                : (isCompleted
                                    ? const Color(0xFF419E83)
                                    : palette.primary(isDark)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Left column: Name, dosage, schedule time, and remaining/next-dose indicator
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              medication.name,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                                color: palette.textPrimary(isDark),
                                decoration: isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationThickness: 2.0,
                                decorationColor: const Color(0xFF50B99B),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              medication.dosage,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: palette.primary(isDark),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                _buildScheduleChip(
                                  palette,
                                  isDark,
                                  medication.scheduledTime,
                                ),
                                if (medication.remainingDoses != null &&
                                    !isCourseFinished)
                                  _buildRemainingChip(
                                    isDark,
                                    medication.remainingDoses!,
                                  ),
                              ],
                            ),
                            if (isCompleted) ...[
                              const SizedBox(height: 6),
                              Text(
                                _buildNextDoseLabel(medication),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isCourseFinished
                                      ? const Color(0xFF50B99B)
                                      : palette.textSecondary(isDark),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(width: 6),

                      // Right side: Top-right high-contrast white 3-dot menu + Primary action button
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildThreeDotMenu(isDark, palette),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: isCompleted
                                ? _buildCompletedBadge(isCourseFinished)
                                : _buildMarkTakenButton(palette, isDark),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Progressive disclosure: only show instructions when user taps the card
                  if (_isInstructionsExpanded &&
                      medication.instructions.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.scaffoldBg(isDark),
                        borderRadius: BorderRadius.circular(10),
                        border:
                            Border.all(color: palette.border(isDark), width: 1),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.notes_rounded,
                            size: 16,
                            color: palette.textSecondary(isDark),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              medication.instructions,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary(isDark),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (isCompleted) {
      return Opacity(
        opacity: 0.65,
        child: cardContent,
      );
    }
    return cardContent;
  }

  Widget _buildThreeDotMenu(bool isDark, AppThemePalette palette) {
    return PopupMenuButton<String>(
      tooltip: 'Medication options',
      padding: EdgeInsets.zero,
      icon: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : palette.progressCardBg(false).withValues(alpha: 0.85),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.more_vert,
          color: Colors.white,
          size: 20,
        ),
      ),
      color: palette.surfaceCard(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: palette.border(isDark), width: 1.2),
      ),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            widget.onEdit?.call();
            break;
          case 'snooze':
            widget.onSnooze?.call();
            break;
          case 'skip':
            widget.onSkipToday?.call();
            break;
          case 'delete':
            widget.onDelete?.call();
            break;
        }
      },
      itemBuilder: (ctx) => [
        PopupMenuItem<String>(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_rounded, size: 19, color: palette.primary(isDark)),
              const SizedBox(width: 10),
              Text(
                'Edit Time & Details',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary(isDark),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'snooze',
          child: Row(
            children: [
              const Icon(Icons.snooze_rounded,
                  size: 19, color: Color(0xFFD97706)),
              const SizedBox(width: 10),
              Text(
                'Snooze',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary(isDark),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'skip',
          child: Row(
            children: [
              Icon(Icons.skip_next_rounded,
                  size: 19, color: palette.textSecondary(isDark)),
              const SizedBox(width: 10),
              Text(
                'Skip Today',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary(isDark),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline_rounded,
                  size: 19, color: Color(0xFFEF4444)),
              SizedBox(width: 10),
              Text(
                'Delete',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMarkTakenButton(AppThemePalette palette, bool isDark) {
    return ElevatedButton(
      onPressed: widget.onToggleTaken,
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.primary(isDark),
        foregroundColor: palette.onPrimary(isDark),
        elevation: 1.5,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: const Text(
        'MARK TAKEN',
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildCompletedBadge(bool isCourseFinished) {
    return InkWell(
      onTap: isCourseFinished ? null : widget.onToggleTaken,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF50B99B).withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFF50B99B),
            width: 1.2,
          ),
        ),
        child: const Text(
          '✓ TAKEN',
          style: TextStyle(
            color: Color(0xFF50B99B),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleChip(
      AppThemePalette palette, bool isDark, String scheduledTime) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: palette.accentSoft(isDark),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.border(isDark), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.access_time_filled,
            color: palette.primary(isDark),
            size: 13,
          ),
          const SizedBox(width: 4),
          Text(
            scheduledTime,
            style: TextStyle(
              color: palette.textPrimary(isDark),
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemainingChip(bool isDark, int remaining) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
          width: 1,
        ),
      ),
      child: Text(
        '$remaining left',
        style: TextStyle(
          color: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildHighRiskStrip() {
    return InkWell(
      onTap: () => setState(() => _isWarningExpanded = !_isWarningExpanded),
      child: Container(
        width: double.infinity,
        color: const Color(0xFFDC2626),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'HIGH-RISK MEDICATION • DOSE LIMIT WARNING',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Icon(
                  _isWarningExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ],
            ),
            if (_isWarningExpanded) ...[
              const SizedBox(height: 6),
              Text(
                widget.medication.overdoseWarning,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
