import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../hydration/calculate_hydration_units.dart';
import '../hydration/format_hydration_volume.dart';
import '../hydration/hydration_container_selector.dart';
import '../hydration/hydration_container_type.dart';
import '../hydration/hydration_unit_size_selector.dart';
import '../services/theme_controller.dart';

/// Senior-Friendly, High-Contrast Hydration Screen.
/// Supports Glass (8, 11, or 12 glasses daily goal), Bottled water (unit sizes),
/// and Tumbler (mostly liter unit sizes), plus configurable interval reminders.
class HydrationScreen extends StatefulWidget {
  const HydrationScreen({super.key});

  @override
  State<HydrationScreen> createState() => _HydrationScreenState();
}

class _HydrationScreenState extends State<HydrationScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  int _totalMl = 0;
  HydrationContainerType _containerType = HydrationContainerType.glass;
  int _targetGlasses = 8;
  int _selectedBottleMl = 500;
  int _selectedTumblerMl = 1000;
  bool _isLoading = true;

  // Hydration Reminder Settings (Default turned off)
  bool _remindersEnabled = false;
  int _intervalHours = 2;

  int get _targetMl => _targetGlasses * kGlassSizeMl;

  int get _activeUnitMl {
    switch (_containerType) {
      case HydrationContainerType.glass:
        return kGlassSizeMl;
      case HydrationContainerType.bottle:
        return _selectedBottleMl;
      case HydrationContainerType.tumbler:
        return _selectedTumblerMl;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadLocalHydration();
  }

  /// Loads today's persisted water intake, container preferences, and reminder settings from SQLite.
  Future<void> _loadLocalHydration() async {
    try {
      final savedMl = await _dbHelper.getHydrationMl();
      final prefs = await _dbHelper.getHydrationPreferences();
      final reminderSettings = await _dbHelper.getHydrationReminderSettings();

      final loadedTargetGlasses = prefs['targetGlasses'] as int;
      final validTarget = kGlassTargetOptions.contains(loadedTargetGlasses)
          ? loadedTargetGlasses
          : 8;

      if (mounted) {
        setState(() {
          _totalMl = savedMl;
          _containerType = HydrationContainerType.fromStorageKey(
            prefs['containerType'] as String?,
          );
          _targetGlasses = validTarget;
          _selectedBottleMl = prefs['bottleSizeMl'] as int;
          _selectedTumblerMl = prefs['tumblerSizeMl'] as int;
          _remindersEnabled = reminderSettings['enabled'] as bool;
          _intervalHours = reminderSettings['intervalHours'] as int;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _savePreferences() async {
    await _dbHelper.setHydrationPreferences(
      containerType: _containerType.storageKey,
      targetGlasses: _targetGlasses,
      bottleSizeMl: _selectedBottleMl,
      tumblerSizeMl: _selectedTumblerMl,
    );
  }

  Future<void> _updateTotalMl(int newMl) async {
    final clamped = newMl.clamp(0, 10000);
    setState(() {
      _totalMl = clamped;
    });
    await _dbHelper.setHydrationMl(clamped);
  }

  Future<void> _addActiveUnit() async {
    final unitMl = _activeUnitMl;
    await _updateTotalMl(_totalMl + unitMl);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF0284C7),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const Icon(Icons.water_drop_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '+1 ${_containerType.label} (${formatHydrationVolume(unitMl)}) logged!',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _removeActiveUnit() async {
    if (_totalMl > 0) {
      await _updateTotalMl(_totalMl - _activeUnitMl);
    }
  }

  Future<void> _resetToday() async {
    await _updateTotalMl(0);
  }

  /// Updates reminder preferences and syncs background alarms
  Future<void> _toggleReminders(bool value) async {
    setState(() => _remindersEnabled = value);
    await _dbHelper.setHydrationReminderSettings(
      enabled: value,
      intervalHours: _intervalHours,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: value ? const Color(0xFF15803D) : const Color(0xFF475569),
        duration: const Duration(seconds: 2),
        content: Text(
          value
              ? '💧 Hydration reminders enabled (Every $_intervalHours hrs)'
              : 'Hydration reminders paused.',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  Future<void> _changeInterval(int hours) async {
    setState(() => _intervalHours = hours);
    await _dbHelper.setHydrationReminderSettings(
      enabled: _remindersEnabled,
      intervalHours: hours,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF0284C7),
        duration: const Duration(seconds: 2),
        content: Text(
          '💧 Reminders updated: Every $hours hours during waking hours (8 AM - 8 PM).',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  IconData _unitIndicatorIcon() {
    switch (_containerType) {
      case HydrationContainerType.glass:
        return Icons.water_drop_rounded;
      case HydrationContainerType.bottle:
        return Icons.local_drink_rounded;
      case HydrationContainerType.tumbler:
        return Icons.local_cafe_rounded;
    }
  }

  String _appBarSubtitle() {
    switch (_containerType) {
      case HydrationContainerType.glass:
        return 'Offline $_targetGlasses-Glass Daily Goal';
      case HydrationContainerType.bottle:
        return 'Offline Bottled Water Goal (${formatHydrationVolume(_targetMl)})';
      case HydrationContainerType.tumbler:
        return 'Offline Tumbler Goal (${formatHydrationVolume(_targetMl)})';
    }
  }

  @override
  Widget build(BuildContext context) {
    final int targetMl = _targetMl;
    final bool goalMet = _totalMl >= targetMl;
    final double progress = (_totalMl / targetMl).clamp(0.0, 1.0);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    final Color activeColor = goalMet ? const Color(0xFF50B99B) : palette.primary(isDark);

    final double currentUnits = calculateHydrationUnits(_totalMl, _activeUnitMl);
    final double targetUnits = calculateHydrationUnits(targetMl, _activeUnitMl);
    final int visualIconCount = _containerType == HydrationContainerType.glass
        ? _targetGlasses
        : targetUnits.ceil().clamp(1, 12);
    final int filledIconCount = _containerType == HydrationContainerType.glass
        ? (_totalMl ~/ kGlassSizeMl)
        : (_totalMl ~/ _activeUnitMl);

    final String primaryButtonLabel =
        '+1 ${_containerType.label.toUpperCase()} (${formatHydrationVolume(_activeUnitMl).toUpperCase()})';

    final String counterTitle = _containerType == HydrationContainerType.glass
        ? 'of $_targetGlasses glasses completed'
        : 'of ${formatHydrationUnits(targetUnits)} ${_containerType.pluralLabel} (${formatHydrationVolume(_activeUnitMl)} each)';

    return Scaffold(
      backgroundColor: palette.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: palette.appBarBg(isDark),
        foregroundColor: palette.appBarFg(isDark),
        elevation: 1,
        toolbarHeight: 70,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hydration',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: palette.appBarFg(isDark),
              ),
            ),
            Text(
              _appBarSubtitle(),
              style: TextStyle(
                fontSize: 14,
                color: palette.appBarSubtitle(isDark),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: palette.primary(isDark),
              ),
            )
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. TOP REMINDER CONTROLLER CARD
                    _buildReminderControllerCard(isDark, palette),

                    const SizedBox(height: 14),

                    // 2. CONTAINER TYPE SELECTOR (Glass / Bottled / Tumbler)
                    HydrationContainerSelector(
                      selected: _containerType,
                      isDark: isDark,
                      palette: palette,
                      onChanged: (type) {
                        setState(() => _containerType = type);
                        _savePreferences();
                      },
                    ),

                    const SizedBox(height: 12),

                    // 3. GLASS GOAL (8/11/12) OR BOTTLE/TUMBLER UNIT SIZE SELECTOR
                    HydrationUnitSizeSelector(
                      containerType: _containerType,
                      targetGlasses: _targetGlasses,
                      bottleSizeMl: _selectedBottleMl,
                      tumblerSizeMl: _selectedTumblerMl,
                      isDark: isDark,
                      palette: palette,
                      onTargetGlassesChanged: (glasses) {
                        setState(() => _targetGlasses = glasses);
                        _savePreferences();
                      },
                      onBottleSizeChanged: (ml) {
                        setState(() => _selectedBottleMl = ml);
                        _savePreferences();
                      },
                      onTumblerSizeChanged: (ml) {
                        setState(() => _selectedTumblerMl = ml);
                        _savePreferences();
                      },
                    ),

                    const SizedBox(height: 16),

                    // 4. MASSIVE VISUAL COUNTER CARD
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: palette.surfaceCard(isDark),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: activeColor,
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            decoration: BoxDecoration(
                              color: goalMet
                                  ? (isDark ? const Color(0xFF1D362F) : const Color(0xFFE5F6F0))
                                  : palette.accentSoft(isDark),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: activeColor,
                                width: 1.8,
                              ),
                            ),
                            child: Text(
                              goalMet ? 'DAILY GOAL REACHED! 🎉' : 'DAILY HYDRATION TARGET',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: activeColor,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // MASSIVE NUMERICAL DISPLAY
                          Text(
                            _containerType == HydrationContainerType.glass
                                ? '${_totalMl ~/ kGlassSizeMl}'
                                : formatHydrationUnits(currentUnits),
                            style: TextStyle(
                              fontSize: 96,
                              height: 1.0,
                              fontWeight: FontWeight.w900,
                              color: activeColor,
                              letterSpacing: -2,
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            counterTitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: palette.textPrimary(isDark),
                            ),
                          ),

                          const SizedBox(height: 6),

                          Text(
                            '$_totalMl ml / $targetMl ml (${formatHydrationVolume(targetMl)})',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary(isDark),
                            ),
                          ),

                          const SizedBox(height: 18),

                          // High Contrast Progress Bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 20,
                              backgroundColor: palette.border(isDark),
                              valueColor: AlwaysStoppedAnimation<Color>(activeColor),
                            ),
                          ),

                          const SizedBox(height: 20),

                          // Visual Container Indicators
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: List.generate(visualIconCount, (index) {
                              final isDrank = index < filledIconCount;
                              return Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: isDrank
                                      ? palette.primary(isDark)
                                      : palette.scaffoldBg(isDark),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isDrank
                                        ? palette.primary(isDark)
                                        : palette.border(isDark),
                                    width: 2.0,
                                  ),
                                ),
                                child: Icon(
                                  _unitIndicatorIcon(),
                                  color: isDrank
                                      ? palette.onPrimary(isDark)
                                      : palette.textSecondary(isDark),
                                  size: 26,
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // 5. FAST LOGGING ACTION BUTTON (Active Container & Unit Size)
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: ElevatedButton.icon(
                        onPressed: _addActiveUnit,
                        icon: const Icon(Icons.add_circle, size: 26),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            primaryButtonLabel,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.primary(isDark),
                          foregroundColor: palette.onPrimary(isDark),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 6. SECONDARY ACTIONS: REMOVE & RESET
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: _totalMl > 0 ? _removeActiveUnit : null,
                              icon: const Icon(Icons.remove_circle_outline, size: 22),
                              label: const Text(
                                'REMOVE 1',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.textPrimary(isDark),
                                side: BorderSide(
                                  color: palette.border(isDark),
                                  width: 1.8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 50,
                            child: OutlinedButton.icon(
                              onPressed: _totalMl > 0 ? _resetToday : null,
                              icon: const Icon(Icons.refresh_rounded, size: 22),
                              label: const Text(
                                'RESET',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFDC244B),
                                side: const BorderSide(color: Color(0xFFDC244B), width: 1.8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // Offline Local Storage Info Note
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: palette.surfaceCard(isDark),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: palette.border(isDark),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.save_rounded,
                            size: 20,
                            color: palette.textSecondary(isDark),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Saved on this device • No internet needed',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: palette.textSecondary(isDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// Top Reminder Scheduler Control Card
  Widget _buildReminderControllerCard(bool isDark, AppThemePalette palette) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surfaceCard(isDark),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _remindersEnabled ? palette.primary(isDark) : palette.border(isDark),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon + Title + Switch
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _remindersEnabled
                      ? palette.accentSoft(isDark)
                      : palette.scaffoldBg(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  size: 24,
                  color: _remindersEnabled
                      ? palette.primary(isDark)
                      : palette.textSecondary(isDark),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hydration Reminders',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: palette.textPrimary(isDark),
                      ),
                    ),
                    Text(
                      _remindersEnabled
                          ? 'Active every $_intervalHours hours (8 AM – 8 PM)'
                          : 'Reminders are currently paused',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _remindersEnabled
                            ? palette.primary(isDark)
                            : palette.textSecondary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _remindersEnabled,
                onChanged: _toggleReminders,
                activeTrackColor: palette.primary(isDark),
              ),
            ],
          ),

          if (_remindersEnabled) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: palette.border(isDark)),
            const SizedBox(height: 12),
            Text(
              'REMINDER INTERVAL:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
                color: palette.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [1, 2, 3, 4].map((hours) {
                final isSelected = _intervalHours == hours;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3.0),
                    child: InkWell(
                      onTap: () => _changeInterval(hours),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? palette.primary(isDark)
                              : palette.scaffoldBg(isDark),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? palette.primary(isDark)
                                : palette.border(isDark),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          'Every ${hours}h',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: isSelected
                                ? palette.onPrimary(isDark)
                                : palette.textPrimary(isDark),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF064E3B).withValues(alpha: 0.3)
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? const Color(0xFF059669) : const Color(0xFFBBF7D0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.bedtime_outlined,
                    size: 16,
                    color: isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Sleep Protected: Reminders only run 8 AM – 8 PM.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
