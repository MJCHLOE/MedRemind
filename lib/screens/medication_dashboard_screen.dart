import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/maintenance_medications.dart';
import '../database/database_helper.dart';
import '../models/adherence_log.dart';
import '../models/medication.dart';
import '../services/firebase_sync_service.dart';
import '../services/notification_service.dart';
import '../services/theme_controller.dart';
import '../widgets/adherence_history_modal.dart';
import '../widgets/medication_card.dart';
import '../widgets/settings_modal.dart';

/// High-Contrast, Senior-Friendly Medication Dashboard UI Screen.
/// Fetches, updates, inserts, and deletes medication records directly via
/// local SQLite storage using [DatabaseHelper] and syncs online with Firebase Firestore.
class MedicationDashboardScreen extends StatefulWidget {
  const MedicationDashboardScreen({super.key});

  @override
  State<MedicationDashboardScreen> createState() =>
      _MedicationDashboardScreenState();
}

enum MedicationFilter { all, remaining, taken, highRisk }

class _MedicationDashboardScreenState extends State<MedicationDashboardScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<Medication> _medications = [];
  bool _isLoading = true;
  MedicationFilter _currentFilter = MedicationFilter.all;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _showProgressCard = true;
  bool _isSyncSuccessExpanded = false;
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    _loadMedications();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _syncTimer?.cancel();
    super.dispose();
  }

  /// Fetches medication checklist directly from the local SQLite database.
  /// Automatically cleans any built-in mock medications so the user tests their own schedules.
  Future<void> _loadMedications() async {
    setState(() => _isLoading = true);

    try {
      // Clean built-in mock medications so user starts completely clean
      await _dbHelper.cleanMockMedications();

      // Reset daily medications from previous days so reusable schedules restart each day
      await _dbHelper.resetMedicationsForNewDay();

      // Fetch fresh records from SQLite table
      final list = await _dbHelper.getAllMedications();

      if (mounted) {
        setState(() {
          _medications = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text(
              'Failed to load medications: $e',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
    }
  }

  int get _takenCount => _medications.where((m) => m.isTaken).length;
  int get _totalCount => _medications.length;
  int get _highRiskCount => _medications.where((m) => m.isHighRisk).length;
  int get _unsyncedCount => _medications.where((m) => !m.isSynced).length;

  List<Medication> get _filteredMedications {
    List<Medication> list;
    switch (_currentFilter) {
      case MedicationFilter.all:
        list = _medications;
        break;
      case MedicationFilter.remaining:
        list = _medications.where((m) => !m.isTaken).toList();
        break;
      case MedicationFilter.taken:
        list = _medications.where((m) => m.isTaken).toList();
        break;
      case MedicationFilter.highRisk:
        list = _medications.where((m) => m.isHighRisk).toList();
        break;
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((m) {
        return m.name.toLowerCase().contains(q) ||
            m.dosage.toLowerCase().contains(q) ||
            m.instructions.toLowerCase().contains(q) ||
            m.category.toLowerCase().contains(q);
      }).toList();
    }

    return list;
  }

  /// Handles checklist toggle and updates the record directly in SQLite.
  /// Sets `lastTakenDate`, adjusts `remainingDoses`, and keeps recurring notifications active.
  Future<void> _handleToggleTaken(Medication med) async {
    if (med.isCourseFinished && med.isTaken) return;
    final willBeTaken = !med.isTaken;

    if (willBeTaken) {
      if (med.isHighRisk) {
        // High-risk critical overdose verification
        final confirmed = await _showHighRiskSafetyDialog(med);
        if (confirmed != true) return;
      } else {
        // Double-dose confirmation dialog for all medications to prevent accidental double intake
        final confirmed = await _showDoubleDoseConfirmationDialog(med);
        if (confirmed != true) return;
      }
    }

    final today = Medication.todayDateKey();
    final int? newRemaining = med.remainingDoses != null
        ? (willBeTaken
            ? (med.remainingDoses! - 1).clamp(0, 99999)
            : med.remainingDoses! + 1)
        : null;

    final updatedMed = med.copyWith(
      isTaken: willBeTaken,
      lastTakenDate: willBeTaken ? today : null,
      clearLastTakenDate: !willBeTaken,
      remainingDoses: newRemaining,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      isSynced: false,
    );

    // Persist mutation directly to SQLite database
    await _dbHelper.updateMedication(updatedMed);

    // Record in Adherence History Log
    final now = DateTime.now().millisecondsSinceEpoch;
    await _dbHelper.insertAdherenceLog(
      AdherenceLog(
        medicationId: med.id,
        medicationName: med.name,
        action: willBeTaken ? 'taken' : 'un-taken',
        timestamp: now,
        scheduledTime: med.scheduledTime,
      ),
    );

    // Refresh from SQLite to ensure UI is 100% synchronized with local storage
    await _loadMedications();

    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: willBeTaken ? const Color(0xFF15803D) : const Color(0xFF0F172A),
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            Expanded(
              child: Text(
                willBeTaken
                    ? '✔ ${med.name} taken'
                    : '↩ ${med.name} not taken',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            if (willBeTaken) ...[
              InkWell(
                onTap: () async {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  await _dbHelper.incrementHydrationGlasses(amount: 1);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: Color(0xFF0284C7),
                        duration: Duration(seconds: 2),
                        content: Row(
                          children: [
                            Icon(Icons.water_drop_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '💧 1 Glass of water logged with dose!',
                                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.water_drop_rounded, size: 14, color: Colors.white),
                      SizedBox(width: 3),
                      Text(
                        '+1 WATER',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            InkWell(
              onTap: () async {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                final reverted = med.copyWith(
                  isTaken: med.isTaken,
                  lastTakenDate: med.lastTakenDate,
                  clearLastTakenDate: med.lastTakenDate == null,
                  remainingDoses: med.remainingDoses,
                  clearRemainingDoses: med.remainingDoses == null,
                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                  isSynced: false,
                );
                await _dbHelper.updateMedication(reverted);
                await _loadMedications();
              },
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'UNDO',
                  style: TextStyle(
                    color: Colors.amberAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Handles snoozing a medication reminder by 10 minutes
  Future<void> _handleSnooze(Medication med) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await NotificationService.instance.snoozeMedication(med, minutes: 10);
    await _dbHelper.insertAdherenceLog(
      AdherenceLog(
        medicationId: med.id,
        medicationName: med.name,
        action: 'snoozed',
        timestamp: now,
        scheduledTime: med.scheduledTime,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFD97706),
        content: Text(
          '⏰ ${med.name} snoozed for 10 minutes.',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  /// Marks today's dose as skipped without decrementing `remainingDoses`.
  Future<void> _handleSkip(Medication med) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final today = Medication.todayDateKey();
    final skippedMed = med.copyWith(
      isTaken: true,
      lastTakenDate: today,
      updatedAt: now,
      isSynced: false,
    );
    await _dbHelper.updateMedication(skippedMed);
    await _dbHelper.insertAdherenceLog(
      AdherenceLog(
        medicationId: med.id,
        medicationName: med.name,
        action: 'skipped',
        timestamp: now,
        scheduledTime: med.scheduledTime,
      ),
    );
    await _loadMedications();

    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF475569),
        duration: const Duration(seconds: 3),
        content: Text(
          '⏭ ${med.name} skipped for today.',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  /// Prompts for confirmation and deletes the medication from notifications, SQLite, and Firebase.
  Future<void> _handleDelete(Medication med) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this medication?'),
        content: Text('Are you sure you want to delete ${med.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await NotificationService.instance.cancelMedicationAlarm(med.id);
    await _dbHelper.deleteMedication(med.id);
    await FirebaseSyncService.instance.deleteRemoteMedication(med.id);
    await _loadMedications();

    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: palette.progressCardBg(isDark),
        duration: const Duration(seconds: 5),
        content: Row(
          children: [
            Expanded(
              child: Text(
                'Deleted "${med.name}"',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: palette.progressCardFg(isDark),
                ),
              ),
            ),
            InkWell(
              onTap: () async {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                await _dbHelper.insertMedication(med);
                await _loadMedications();
              },
              borderRadius: BorderRadius.circular(6),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Text(
                  'UNDO',
                  style: TextStyle(
                    color: Color(0xFFF6CB52),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Senior-friendly Double-Dose Confirmation Dialog for standard medications
  Future<bool?> _showDoubleDoseConfirmationDialog(Medication med) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF0F172A), width: 2.5),
          ),
          backgroundColor: Colors.white,
          titlePadding: EdgeInsets.zero,
          title: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFF0F172A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Confirm Dose Taken',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Are you sure you want to mark:',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 6),
              Text(
                med.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Dosage: ${med.dosage}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0284C7),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 20, color: Color(0xFF334155)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Prevents accidental double-dosing. Only confirm if you have swallowed this dose.',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF64748B), width: 2),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'NOT YET',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'YES, TAKEN',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// High-contrast safety verification dialog for high-risk medications
  Future<bool?> _showHighRiskSafetyDialog(Medication med) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFDC2626), width: 3),
          ),
          backgroundColor: Colors.white,
          titlePadding: EdgeInsets.zero,
          title: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: const BoxDecoration(
              color: Color(0xFFDC2626),
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
            ),
            child: Row(
              children: const [
                Icon(Icons.warning_amber_rounded, color: Colors.white, size: 32),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'High-Risk Drug Check',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'You are marking:',
                style: TextStyle(fontSize: 16, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 4),
              Text(
                med.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFF87171), width: 1.5),
                ),
                child: Text(
                  med.overdoseWarning,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF991B1B),
                    height: 1.35,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Please double check: Have you confirmed this is your EXACT prescribed dose and interval?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          actionsPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF64748B), width: 2),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'CANCEL',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF334155),
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text(
                'CONFIRM DOSE',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Displays senior-friendly centered modal to insert a new medication into SQLite.
  Future<void> _showAddMedicationDialog() => _showAddOrEditMedicationDialog();

  /// Displays senior-friendly centered modal to insert or edit a medication in SQLite.
  Future<void> _showAddOrEditMedicationDialog({Medication? existing}) async {
    final isEditing = existing != null;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final dosageController = TextEditingController(text: existing?.dosage ?? '500mg');
    final instructionController = TextEditingController(text: existing?.instructions ?? '');
    final totalDosesController = TextEditingController(
      text: existing?.remainingDoses != null ? '${existing!.remainingDoses}' : '',
    );

    // Delivery Form: 'Tablet', 'Skin Patch', 'Injection', 'Liquid Drops'
    const validDeliveryForms = ['Tablet', 'Skin Patch', 'Injection', 'Liquid Drops'];
    String selectedMedicineType =
        (existing != null && validDeliveryForms.contains(existing.category))
            ? existing.category
            : 'Tablet';

    // Schedule Type: 'daily' (Every 1 Day), 'interval' (Every X Hours)
    String scheduleType = 'daily';
    int selectedIntervalHours = 8;
    TimeOfDay selectedSpecificTime = const TimeOfDay(hour: 8, minute: 0);

    if (existing != null) {
      final rawSched = existing.scheduledTime.trim();
      final lowerSched = rawSched.toLowerCase();
      if (lowerSched.contains('every') && lowerSched.contains('hour')) {
        scheduleType = 'interval';
        final m = RegExp(r'(\d+)').firstMatch(lowerSched);
        if (m != null) {
          selectedIntervalHours = int.parse(m.group(1)!);
        }
      } else {
        scheduleType = 'daily';
        final timeMatch = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(rawSched);
        if (timeMatch != null) {
          int h = int.parse(timeMatch.group(1)!);
          final min = int.parse(timeMatch.group(2)!);
          final isPM = rawSched.toUpperCase().contains('PM');
          final isAM = rawSched.toUpperCase().contains('AM');
          if (isPM && h < 12) h += 12;
          if (isAM && h == 12) h = 0;
          selectedSpecificTime = TimeOfDay(hour: h, minute: min);
        }
      }
    }

    // Collapsible Schedule section, open by default
    bool isScheduleExpanded = true;

    List<MedicineSuggestion> liveSuggestions = [];
    bool isSuggestionSelected = isEditing;

    // Helper to set preset dosage directly with unit included
    void parsePresetDosage(String rawDosage) {
      final trimmed = rawDosage.trim();
      dosageController.text = trimmed.isNotEmpty ? trimmed : '500mg';
    }

    // Unified dosages with units included per delivery type
    List<String> getAvailableDosages(String medType, String currentText) {
      List<String> base;
      switch (medType) {
        case 'Injection':
          base = [
            '200mg',
            '100mg',
            '50mg',
            '150mg',
            '250mg',
            '300mg',
            '500mg',
            '10 Units',
            '20 Units',
            '100 Units/ml',
            '1 Injection',
          ];
          break;
        case 'Liquid Drops':
          base = ['2 Drops', '1 Drop', '3 Drops', '5 Drops', '10 Drops', '5 ml', '10 ml'];
          break;
        case 'Skin Patch':
          base = ['1 Patch', '1 Patch (24hr)', '25 mcg/hr', '50 mcg/hr'];
          break;
        case 'Tablet':
        default:
          base = ['500mg', '250mg', '100mg', '50mg', '20mg', '10mg', '5 mg', '1 Tablet', '2 Tablets', '1 Capsule'];
          break;
      }
      final trimmed = currentText.trim();
      if (trimmed.isNotEmpty && !base.contains(trimmed)) {
        return [trimmed, ...base];
      }
      return base;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            String formatClockTime(TimeOfDay t) {
              final hourOfPeriod = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
              final minute = t.minute.toString().padLeft(2, '0');
              final period = t.period == DayPeriod.am ? 'AM' : 'PM';
              return '$hourOfPeriod:$minute $period';
            }

            final finalScheduleString = scheduleType == 'daily'
                ? 'Every 1 Day (${formatClockTime(selectedSpecificTime)})'
                : (scheduleType == 'interval'
                    ? 'Every $selectedIntervalHours Hours'
                    : formatClockTime(selectedSpecificTime));

            final isHighRiskDetected =
                Medication.isHighRiskDrugName(nameController.text.trim());

            final currentDosageGuide = getDosageGuide(nameController.text.trim());

            void onDrugNameChanged(String val) {
              setModalState(() {
                isSuggestionSelected = false;
                liveSuggestions = getLiveMedicineSuggestions(val);
              });
            }

            void selectSuggestion(MedicineSuggestion suggestion) {
              setModalState(() {
                isSuggestionSelected = true;
                liveSuggestions = [];
                nameController.text = suggestion.name;
                parsePresetDosage(suggestion.defaultDosage ?? '');
                instructionController.text = suggestion.defaultInstructions ?? '';
                selectedMedicineType = suggestion.category;

                final sched = suggestion.defaultSchedule;
                if (sched != null && sched.contains('Hour')) {
                  scheduleType = 'interval';
                  final match = RegExp(r'(\d+)').firstMatch(sched);
                  if (match != null) {
                    selectedIntervalHours = int.parse(match.group(1)!);
                  }
                } else {
                  scheduleType = 'daily';
                }
              });
            }

            final isDark = Theme.of(ctx).brightness == Brightness.dark || ThemeController.instance.isDarkMode;
            final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
            final dialogBorder = isDark ? const Color(0xFF334155) : const Color(0xFF0F172A);
            final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
            final subtitleColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
            final fieldBg = isDark ? const Color(0xFF0F172A) : Colors.white;
            final fieldBorder = isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);
            final fieldText = isDark ? Colors.white : const Color(0xFF0F172A);
            final fieldLabel = isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569);
            final fieldHint = isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
            final chipBg = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);
            final chipBorder = isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);
            final chipText = isDark ? Colors.white : const Color(0xFF0F172A);
            final containerBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
            final containerBorder = isDark ? const Color(0xFF334155) : const Color(0xFF94A3B8);
            final primaryBtnBg = isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A);

            return Dialog(
              backgroundColor: dialogBg,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: dialogBorder, width: 2.5),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(
                  padding: const EdgeInsets.all(22.0),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header with Title and explicit Exit Button (X)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                isEditing ? 'Edit Medication' : 'Add Medication',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w900,
                                  color: titleColor,
                                ),
                              ),
                            ),
                            // Direct Exit X Button
                            IconButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              icon: Icon(Icons.close_rounded, size: 28, color: titleColor),
                              tooltip: 'Close',
                              splashRadius: 24,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choose common maintenance medicines or type your own. Non-medicines are automatically blocked.',
                          style: TextStyle(
                            fontSize: 13,
                            color: subtitleColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Common Maintenance Medicines Quick-Select Presets
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.local_hospital_rounded, size: 16, color: Color(0xFF0284C7)),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Common Maintenance Medicines (Tap to autofill):',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: commonMaintenanceMedications.map((preset) {
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6.0),
                                    child: ActionChip(
                                      avatar: Icon(
                                        preset.isHighRisk
                                            ? Icons.warning_amber_rounded
                                            : (preset.category == 'Injection'
                                                ? Icons.vaccines_rounded
                                                : (preset.category == 'Skin Patch'
                                                    ? Icons.healing_rounded
                                                    : (preset.category == 'Liquid Drops'
                                                        ? Icons.water_drop_rounded
                                                        : Icons.medication_rounded))),
                                        size: 16,
                                        color: preset.isHighRisk
                                            ? const Color(0xFFDC2626)
                                            : const Color(0xFF0284C7),
                                      ),
                                      label: Text(preset.name),
                                      backgroundColor: preset.isHighRisk
                                          ? (isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2))
                                          : chipBg,
                                      side: BorderSide(
                                        color: preset.isHighRisk
                                            ? const Color(0xFFDC2626)
                                            : chipBorder,
                                        width: 1.2,
                                      ),
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: preset.isHighRisk
                                            ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                                            : chipText,
                                      ),
                                      onPressed: () {
                                        setModalState(() {
                                          isSuggestionSelected = true;
                                          liveSuggestions = [];
                                          nameController.text = preset.name;
                                          parsePresetDosage(preset.defaultDosage);
                                          instructionController.text = preset.defaultInstructions;
                                          selectedMedicineType = preset.category;

                                          if (preset.defaultSchedule.contains('Hour')) {
                                            scheduleType = 'interval';
                                            final match = RegExp(r'(\d+)')
                                                .firstMatch(preset.defaultSchedule);
                                            if (match != null) {
                                              selectedIntervalHours =
                                                  int.parse(match.group(1)!);
                                            }
                                          } else {
                                            scheduleType = 'daily';
                                          }
                                        });
                                      },
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Medicine Type Selection Dropdown (Clean, uncluttered, senior-friendly)
                        DropdownButtonFormField<String>(
                          key: ValueKey('med_type_$selectedMedicineType'),
                          initialValue: selectedMedicineType,
                          dropdownColor: dialogBg,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: fieldText,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Medicine Type / Delivery Form',
                            labelStyle: TextStyle(fontWeight: FontWeight.w800, color: fieldLabel),
                            filled: true,
                            fillColor: fieldBg,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 1.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A),
                                width: 2.2,
                              ),
                            ),
                          ),
                          items: [
                            {'type': 'Tablet', 'icon': Icons.medication_rounded, 'label': 'Tablet / Pill / Capsule'},
                            {'type': 'Skin Patch', 'icon': Icons.healing_rounded, 'label': 'Skin Patch / Topical'},
                            {'type': 'Injection', 'icon': Icons.vaccines_rounded, 'label': 'Injection / Insulin (Units)'},
                            {'type': 'Liquid Drops', 'icon': Icons.water_drop_rounded, 'label': 'Liquid Drops / Syrup'},
                          ].map((mType) {
                            return DropdownMenuItem<String>(
                              value: mType['type'] as String,
                              child: Row(
                                children: [
                                  Icon(
                                    mType['icon'] as IconData,
                                    size: 20,
                                    color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    mType['label'] as String,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: fieldText,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() {
                                selectedMedicineType = val;
                                if (selectedMedicineType == 'Injection') {
                                  dosageController.text = '200mg';
                                } else if (selectedMedicineType == 'Skin Patch') {
                                  dosageController.text = '1 Patch';
                                } else if (selectedMedicineType == 'Liquid Drops') {
                                  dosageController.text = '2 Drops';
                                } else {
                                  dosageController.text = '500mg';
                                }
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),

                        // Medication Name with High-Risk RED BORDER, Multiline Expansion & Help Tooltip
                        TextField(
                          controller: nameController,
                          onChanged: onDrugNameChanged,
                          minLines: 1,
                          maxLines: 3,
                          keyboardType: TextInputType.multiline,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isHighRiskDetected
                                ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                                : fieldText,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Medication Name (e.g. Painkillers, Biogesic, Amlodipine)',
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: isHighRiskDetected ? const Color(0xFFDC2626) : fieldLabel,
                            ),
                            hintStyle: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: fieldHint,
                            ),
                            suffixIcon: Tooltip(
                              triggerMode: TooltipTriggerMode.tap,
                              message: 'Enter the exact name of your medicine (e.g. Amlodipine, Paracetamol, Insulin).',
                              child: Icon(
                                Icons.help_outline_rounded,
                                color: isHighRiskDetected ? const Color(0xFFDC2626) : const Color(0xFF64748B),
                                size: 20,
                              ),
                            ),
                            filled: true,
                            fillColor: isHighRiskDetected
                                ? (isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2))
                                : fieldBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isHighRiskDetected ? const Color(0xFFDC2626) : fieldBorder,
                                width: isHighRiskDetected ? 2.5 : 2.0,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isHighRiskDetected ? const Color(0xFFDC2626) : fieldBorder,
                                width: isHighRiskDetected ? 2.5 : 1.8,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isHighRiskDetected
                                    ? const Color(0xFFDC2626)
                                    : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A)),
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),

                        // LIVE PREDICTIVE MEDICATION SUGGESTIONS (Disappears upon selection)
                        if (!isSuggestionSelected && liveSuggestions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: containerBg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF0284C7),
                                width: 2.0,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x18000000),
                                  blurRadius: 6,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.search_rounded, size: 16, color: Color(0xFF0284C7)),
                                      const SizedBox(width: 6),
                                      const Expanded(
                                        child: Text(
                                          'Medication Suggestions (Tap to choose):',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF0284C7),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${liveSuggestions.length} found',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: subtitleColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Divider(height: 1, thickness: 1, color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                ...liveSuggestions.map((suggestion) {
                                  final iconData = suggestion.isHighRisk
                                      ? Icons.warning_amber_rounded
                                      : (suggestion.category == 'Injection'
                                          ? Icons.vaccines_rounded
                                          : (suggestion.category == 'Skin Patch'
                                              ? Icons.healing_rounded
                                              : (suggestion.category == 'Liquid Drops'
                                                  ? Icons.water_drop_rounded
                                                  : Icons.medication_rounded)));
                                  final iconColor = suggestion.isHighRisk
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF0284C7);

                                  return InkWell(
                                    key: Key('live_suggestion_${suggestion.name}'),
                                    onTap: () => selectSuggestion(suggestion),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      child: Row(
                                        children: [
                                          Icon(iconData, size: 20, color: iconColor),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Flexible(
                                                      child: Text(
                                                        suggestion.name,
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: FontWeight.w800,
                                                          color: suggestion.isHighRisk
                                                              ? const Color(0xFFEF4444)
                                                              : fieldText,
                                                        ),
                                                      ),
                                                    ),
                                                    if (suggestion.isHighRisk) ...[
                                                      const SizedBox(width: 6),
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFFFEE2E2),
                                                          borderRadius: BorderRadius.circular(4),
                                                          border: Border.all(color: const Color(0xFFDC2626), width: 1),
                                                        ),
                                                        child: const Text(
                                                          'HIGH-ALERT',
                                                          style: TextStyle(
                                                            fontSize: 9,
                                                            fontWeight: FontWeight.w900,
                                                            color: Color(0xFFDC2626),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  suggestion.subtitle != null
                                                      ? '${suggestion.subtitle} • ${suggestion.category} (${suggestion.defaultDosage ?? ""})'
                                                      : '${suggestion.category} • ${suggestion.defaultDosage ?? ""}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: subtitleColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Color(0xFF94A3B8)),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // Unified Dosage Dropdown (with units directly included, e.g. "200mg", "10 Units", "1 Tablet")
                        DropdownButtonFormField<String>(
                          key: ValueKey('dosage_${selectedMedicineType}_${dosageController.text}'),
                          initialValue: dosageController.text.isNotEmpty &&
                                  getAvailableDosages(selectedMedicineType, dosageController.text)
                                      .contains(dosageController.text)
                              ? dosageController.text
                              : getAvailableDosages(selectedMedicineType, '').first,
                          dropdownColor: dialogBg,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: fieldText,
                          ),
                          decoration: InputDecoration(
                            labelText: selectedMedicineType == 'Injection'
                                ? 'Dosage on Syringe (e.g. 200mg, 10 Units)'
                                : 'Dosage (e.g. 500mg, 1 Tablet, 2 Drops)',
                            labelStyle: TextStyle(fontWeight: FontWeight.w700, color: fieldLabel),
                            filled: true,
                            fillColor: fieldBg,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 1.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A),
                                width: 2.2,
                              ),
                            ),
                          ),
                          items: getAvailableDosages(selectedMedicineType, dosageController.text).map((dose) {
                            return DropdownMenuItem<String>(
                              value: dose,
                              child: Text(
                                dose,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: fieldText,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() {
                                dosageController.text = val;
                              });
                            }
                          },
                        ),

                        // DOSAGE GUIDE BOX (With Red Border for High Risk Drugs like Insulin)
                        if (currentDosageGuide != null && currentDosageGuide.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isHighRiskDetected
                                  ? (isDark ? const Color(0xFF450A0A) : const Color(0xFFFEF2F2))
                                  : (isDark ? const Color(0xFF0C4A6E) : const Color(0xFFF0F9FF)),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isHighRiskDetected ? const Color(0xFFDC2626) : const Color(0xFF0284C7),
                                width: isHighRiskDetected ? 2.2 : 1.5,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      isHighRiskDetected
                                          ? Icons.health_and_safety_rounded
                                          : Icons.info_outline_rounded,
                                      size: 18,
                                      color: isHighRiskDetected
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFF0284C7),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        isHighRiskDetected
                                            ? 'HIGH-RISK DOSAGE & SAFETY GUIDE'
                                            : 'RECOMMENDED DOSAGE GUIDE',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900,
                                          color: isHighRiskDetected
                                              ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B))
                                              : (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1)),
                                          letterSpacing: 0.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  currentDosageGuide,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isHighRiskDetected
                                        ? (isDark ? const Color(0xFFFEE2E2) : const Color(0xFF7F1D1D))
                                        : (isDark ? const Color(0xFFBAE6FD) : const Color(0xFF0C4A6E)),
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 14),

                        // COLLAPSIBLE MEDICATION SCHEDULE SELECTOR (Opened by default)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: containerBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: containerBorder, width: 1.8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InkWell(
                                onTap: () {
                                  setModalState(() {
                                    isScheduleExpanded = !isScheduleExpanded;
                                  });
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Row(
                                  children: [
                                    Icon(Icons.notifications_active_rounded, size: 20, color: titleColor),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Medication Schedule',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: titleColor,
                                            ),
                                          ),
                                          Text(
                                            finalScheduleString,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFF0284C7),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Tooltip(
                                      triggerMode: TooltipTriggerMode.tap,
                                      message: 'Set a recurring daily notification time or an interval in hours.',
                                      child: Icon(Icons.help_outline_rounded, size: 20, color: Color(0xFF64748B)),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      isScheduleExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                      color: titleColor,
                                      size: 24,
                                    ),
                                  ],
                                ),
                              ),
                              if (isScheduleExpanded) ...[
                                const SizedBox(height: 10),
                                // 2 Category Selector Tabs
                                Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => setModalState(() => scheduleType = 'daily'),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          decoration: BoxDecoration(
                                            color: scheduleType == 'daily'
                                                ? (isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A))
                                                : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: scheduleType == 'daily'
                                                  ? (isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A))
                                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Text(
                                            'Daily',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: scheduleType == 'daily'
                                                  ? Colors.white
                                                  : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => setModalState(() => scheduleType = 'interval'),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(vertical: 8),
                                          decoration: BoxDecoration(
                                            color: scheduleType == 'interval'
                                                ? (isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A))
                                                : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: scheduleType == 'interval'
                                                  ? (isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A))
                                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Text(
                                            'Every X Hours',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: scheduleType == 'interval'
                                                  ? Colors.white
                                                  : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155)),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),

                                if (scheduleType == 'daily') ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFBFDBFE)),
                                    ),
                                    child: Text(
                                      'Repeats once daily at your chosen notification time.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF1E40AF),
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () async {
                                      final picked = await showTimePicker(
                                        context: ctx,
                                        initialTime: selectedSpecificTime,
                                        helpText: 'SELECT DAILY NOTIFICATION TIME',
                                      );
                                      if (picked != null) {
                                        setModalState(() {
                                          selectedSpecificTime = picked;
                                        });
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      decoration: BoxDecoration(
                                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: isDark ? const Color(0xFF334155) : const Color(0xFF0F172A),
                                          width: 1.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Daily Notification Time:',
                                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: titleColor),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.access_time_filled, size: 18, color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A)),
                                              const SizedBox(width: 6),
                                              Text(
                                                formatClockTime(selectedSpecificTime),
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w900,
                                                  color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ] else ...[
                                  // Interval Options: Every 2h, 4h, 6h, 8h, 12h
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [2, 4, 6, 8, 12].map((hours) {
                                      final isSelected = selectedIntervalHours == hours;
                                      return ChoiceChip(
                                        label: Text('Every $hours Hours'),
                                        selected: isSelected,
                                        onSelected: (val) {
                                          if (val) {
                                            setModalState(() => selectedIntervalHours = hours);
                                          }
                                        },
                                        selectedColor: isDark ? const Color(0xFF0284C7) : const Color(0xFF0F172A),
                                        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                        side: BorderSide(
                                          color: isSelected
                                              ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A))
                                              : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                        ),
                                        labelStyle: TextStyle(
                                          color: isSelected ? Colors.white : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF0F172A)),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Multiline Expandable Instructions with Help Tooltip
                        TextField(
                          controller: instructionController,
                          minLines: 2,
                          maxLines: 5,
                          keyboardType: TextInputType.multiline,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: fieldText),
                          decoration: InputDecoration(
                            labelText: 'Instructions (e.g. Take with warm water after food)',
                            labelStyle: TextStyle(fontWeight: FontWeight.w700, color: fieldLabel),
                            hintStyle: TextStyle(fontWeight: FontWeight.w600, color: fieldHint),
                            filled: true,
                            fillColor: fieldBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 1.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A),
                                width: 2.2,
                              ),
                            ),
                            suffixIcon: const Tooltip(
                              triggerMode: TooltipTriggerMode.tap,
                              message: 'Special instructions: e.g. take with food, drink water, or take at bedtime.',
                              child: Icon(Icons.help_outline_rounded, color: Color(0xFF64748B), size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // HIGH-RISK NOTICE BANNER (Only driven by strict hardcoded drug list)
                        if (isHighRiskDetected) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFDC2626), width: 1.5),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'HIGH-RISK DRUG: Dose limit & overdose warning will be shown on card.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Optional numeric input for finite medication courses
                        TextField(
                          controller: totalDosesController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: fieldText),
                          decoration: InputDecoration(
                            labelText: 'Total Tablets/Doses (leave blank for daily)',
                            labelStyle: TextStyle(fontWeight: FontWeight.w700, color: fieldLabel),
                            hintText: 'e.g. 21 for a 7-day course',
                            hintStyle: TextStyle(fontWeight: FontWeight.w600, color: fieldHint),
                            filled: true,
                            fillColor: fieldBg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 2),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(color: fieldBorder, width: 1.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0F172A),
                                width: 2.2,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: () async {
                              final name = nameController.text.trim();
                              if (name.isEmpty) return;

                              // NON-MEDICINE VALIDATION: Block non-medicines and alert user
                              final validation = validateMedicineName(name);
                              if (!validation.isValid) {
                                await showDialog<void>(
                                  context: ctx,
                                  builder: (alertCtx) => AlertDialog(
                                    backgroundColor: dialogBg,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                      side: const BorderSide(color: Color(0xFFDC2626), width: 2),
                                    ),
                                    title: Row(
                                      children: [
                                        const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626), size: 28),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Not a Medicine',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w900,
                                              color: titleColor,
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    content: Text(
                                      validation.errorMessage ??
                                          '"$name" is not recognized as a medicine or pharmaceutical product. MedRemind is exclusively for medications, patches, injections, and medical drops.\n\nPlease enter a recognized medication name.',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                                        height: 1.4,
                                      ),
                                    ),
                                    actions: [
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: primaryBtnBg,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        ),
                                        onPressed: () => Navigator.of(alertCtx).pop(),
                                        child: const Text('OK, EDIT NAME', style: TextStyle(fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                );
                                return;
                              }

                              final finalDosage = dosageController.text.trim().isNotEmpty
                                  ? dosageController.text.trim()
                                  : (selectedMedicineType == 'Injection' ? '200mg' : '500mg');
                              final finalInstructions = instructionController.text.trim().isEmpty
                                  ? 'Take as prescribed.'
                                  : instructionController.text.trim();
                              final parsedDoses = int.tryParse(totalDosesController.text.trim());
                              final int? finalRemainingDoses =
                                  (parsedDoses != null && parsedDoses > 0) ? parsedDoses : null;

                              if (isEditing) {
                                final updatedMed = existing.copyWith(
                                  name: name,
                                  dosage: finalDosage,
                                  scheduledTime: finalScheduleString,
                                  instructions: finalInstructions,
                                  category: selectedMedicineType,
                                  remainingDoses: finalRemainingDoses,
                                  clearRemainingDoses: finalRemainingDoses == null,
                                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                                  isSynced: false,
                                );
                                await NotificationService.instance
                                    .cancelMedicationAlarm(existing.id);
                                await _dbHelper.updateMedication(updatedMed);
                              } else {
                                final newMed = Medication(
                                  id: 'med_${DateTime.now().millisecondsSinceEpoch}',
                                  name: name,
                                  dosage: finalDosage,
                                  scheduledTime: finalScheduleString,
                                  instructions: finalInstructions,
                                  category: selectedMedicineType,
                                  isTaken: false,
                                  updatedAt: DateTime.now().millisecondsSinceEpoch,
                                  isSynced: false,
                                  remainingDoses: finalRemainingDoses,
                                );
                                await _dbHelper.insertMedication(newMed);
                              }

                              if (ctx.mounted) {
                                Navigator.of(ctx).pop();
                              }
                              await _loadMedications();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primaryBtnBg,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text(
                              isEditing ? 'SAVE CHANGES' : 'SAVE TO LIST',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Synchronizes local SQLite records with Firebase Cloud Firestore (if signed in with Google)
  /// or opens the Google Sign-In & Cloud Sync dialog.
  Future<void> _syncOfflineChanges() async {
    final syncService = FirebaseSyncService.instance;

    if (!syncService.isSignedIn) {
      await _showGoogleCloudSyncModal();
      return;
    }

    final result = await syncService.syncAll();
    await _loadMedications();

    if (!mounted) return;

    if (result.success) {
      setState(() {
        _isSyncSuccessExpanded = true;
      });

      _syncTimer?.cancel();
      _syncTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() {
            _isSyncSuccessExpanded = false;
          });
        }
      });
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: result.success ? const Color(0xFF15803D) : const Color(0xFFDC2626),
        duration: const Duration(seconds: 3),
        content: Text(
          result.message,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
        ),
      ),
    );
  }

  /// Displays a dialog for Google Account Sign-In and Online Cloud Sync.
  Future<void> _showGoogleCloudSyncModal() async {
    bool isWorking = false;
    String? statusMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            final syncService = FirebaseSyncService.instance;
            final user = syncService.currentUser;
            final isDark = Theme.of(context).brightness == Brightness.dark;

            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFF0F172A),
                  width: 2,
                ),
              ),
              title: Row(
                children: [
                  const Icon(Icons.cloud_sync_rounded, color: Color(0xFF0284C7), size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Google Cloud Sync',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? Colors.white70 : const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (user != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.verified_user_rounded, color: Color(0xFF16A34A), size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    user.displayName ?? 'Google Account Connected',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: Color(0xFF166534),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (user.email != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                user.email!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: isWorking
                            ? null
                            : () async {
                                setModalState(() {
                                  isWorking = true;
                                  statusMsg = 'Syncing with Cloud Firestore...';
                                });
                                final res = await syncService.syncAll();
                                await _loadMedications();
                                if (!ctx.mounted) return;
                                setModalState(() {
                                  isWorking = false;
                                  statusMsg = res.message;
                                });
                                if (res.success) {
                                  setState(() => _isSyncSuccessExpanded = true);
                                  _syncTimer?.cancel();
                                  _syncTimer = Timer(const Duration(seconds: 3), () {
                                    if (mounted) setState(() => _isSyncSuccessExpanded = false);
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF16A34A),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.sync_rounded),
                        label: const Text(
                          'SYNC NOW WITH FIREBASE',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: isWorking
                            ? null
                            : () async {
                                await syncService.signOut();
                                setModalState(() {
                                  statusMsg = 'Signed out of Google Account.';
                                });
                              },
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Sign Out'),
                      ),
                    ] else ...[
                      Text(
                        'Sign in with your Google Account to back up and synchronize your medication schedule and today\'s progress online via Firebase.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: isWorking
                            ? null
                            : () async {
                                setModalState(() {
                                  isWorking = true;
                                  statusMsg = 'Signing in with Google...';
                                });
                                try {
                                  final signedInUser = await syncService.signInWithGoogle();
                                  await _loadMedications();
                                  if (!ctx.mounted) return;
                                  setModalState(() {
                                    isWorking = false;
                                    statusMsg = signedInUser != null
                                        ? '✔ Signed in as ${signedInUser.email ?? signedInUser.displayName} & synced!'
                                        : 'Google Sign-In canceled.';
                                  });
                                  if (signedInUser != null) {
                                    setState(() => _isSyncSuccessExpanded = true);
                                    _syncTimer?.cancel();
                                    _syncTimer = Timer(const Duration(seconds: 3), () {
                                      if (mounted) setState(() => _isSyncSuccessExpanded = false);
                                    });
                                  }
                                } catch (e) {
                                  if (!ctx.mounted) return;
                                  setModalState(() {
                                    isWorking = false;
                                    statusMsg = 'Google Sign-In failed: $e';
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0284C7),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.account_circle_rounded, size: 22),
                        label: const Text(
                          'SIGN IN WITH GOOGLE',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14.5),
                        ),
                      ),
                    ],

                    if (statusMsg != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF94A3B8)),
                        ),
                        child: Text(
                          statusMsg!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Single compact Synced / Saved Locally status pill in the top AppBar
  Widget _buildSyncButton() {
    return ListenableBuilder(
      listenable: FirebaseSyncService.instance,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final palette = ThemeController.instance.palette;
        final isSignedIn = FirebaseSyncService.instance.isSignedIn;
        final isSyncing = FirebaseSyncService.instance.isSyncing;
        final isSynced = isSignedIn && _unsyncedCount == 0;
        final fg = palette.appBarFg(isDark);

        return Tooltip(
          triggerMode: TooltipTriggerMode.tap,
          message: isSynced
              ? 'Synced with Google Cloud'
              : (isSignedIn
                  ? 'Tap to sync $_unsyncedCount local changes'
                  : 'Saved Locally • Tap to Sign in & Sync Online'),
          child: InkWell(
            onTap: isSyncing ? null : _syncOfflineChanges,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (isSynced || _isSyncSuccessExpanded)
                    ? const Color(0xFF50B99B)
                    : fg.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: (isSynced || _isSyncSuccessExpanded)
                      ? const Color(0xFF76C8B1)
                      : fg.withValues(alpha: 0.28),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    (isSynced || _isSyncSuccessExpanded)
                        ? Icons.cloud_done_rounded
                        : Icons.cloud_off_rounded,
                    color: (isSynced || _isSyncSuccessExpanded) ? Colors.white : fg,
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    (isSynced || _isSyncSuccessExpanded) ? 'Synced' : 'Saved Locally',
                    style: TextStyle(
                      color: (isSynced || _isSyncSuccessExpanded) ? Colors.white : fg,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Hamburger Menu Drawer grouping Google Cloud Sync, Settings, and Adherence History into a clean list.
  Widget _buildHamburgerDrawer() {
    return ListenableBuilder(
      listenable: Listenable.merge([
        FirebaseSyncService.instance,
        ThemeController.instance,
      ]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final palette = ThemeController.instance.palette;
        final syncService = FirebaseSyncService.instance;
        final user = syncService.currentUser;

        return Drawer(
          backgroundColor: palette.drawerBg(isDark),
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  decoration: BoxDecoration(
                    color: palette.appBarBg(isDark),
                    border: Border(bottom: BorderSide(color: palette.border(isDark), width: 1.2)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: palette.appBarFg(isDark).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.medication_liquid_rounded,
                          color: palette.appBarFg(isDark),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MedRemind',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: palette.appBarFg(isDark),
                                letterSpacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user != null ? 'Google Cloud Connected' : 'Offline & Cloud Ready',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.appBarSubtitle(isDark),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      // Google Account & Firebase Cloud Sync tile
                      ListTile(
                        leading: Icon(
                          user != null ? Icons.cloud_done_rounded : Icons.account_circle_outlined,
                          color: user != null ? const Color(0xFF50B99B) : palette.primary(isDark),
                        ),
                        title: Text(
                          user != null
                              ? (user.displayName ?? user.email ?? 'Google Account')
                              : 'Sign in with Google',
                          style: TextStyle(
                            color: palette.drawerFg(isDark),
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          user != null
                              ? 'Tap to sync with Firebase Cloud'
                              : 'Back up & sync medications online',
                          style: TextStyle(color: palette.drawerSubtext(isDark), fontSize: 12),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          _showGoogleCloudSyncModal();
                        },
                      ),
                      Divider(color: palette.border(isDark), height: 1),
                      ListTile(
                        leading: Icon(Icons.settings_outlined, color: palette.primary(isDark)),
                        title: Text(
                          'Settings',
                          style: TextStyle(
                            color: palette.drawerFg(isDark),
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          'Theme, Colors & Font scaling',
                          style: TextStyle(color: palette.drawerSubtext(isDark), fontSize: 12),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          showDialog(
                            context: context,
                            builder: (ctx) => const SettingsModal(),
                          );
                        },
                      ),
                      Divider(color: palette.border(isDark), height: 1),
                      ListTile(
                        leading: Icon(Icons.history_rounded, color: palette.primary(isDark)),
                        title: Text(
                          'Adherence History',
                          style: TextStyle(
                            color: palette.drawerFg(isDark),
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Text(
                          'Dose logs and adherence records',
                          style: TextStyle(color: palette.drawerSubtext(isDark), fontSize: 12),
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (ctx) => const AdherenceHistoryModal(),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                Container(
                  padding: const EdgeInsets.all(14),
                  color: palette.accentSoft(isDark),
                  child: Text(
                    'MedRemind • Offline-First + Firebase Cloud Sync',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: palette.drawerSubtext(isDark),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Soft, accessible Search Bar for current scheduled medications with Help Tooltip
  Widget _buildSearchBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: palette.surfaceCard(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _searchQuery.isNotEmpty
              ? palette.primary(isDark)
              : palette.border(isDark),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: palette.textPrimary(isDark),
        ),
        decoration: InputDecoration(
          hintText: 'Search scheduled medications...',
          hintStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary(isDark),
          ),
          prefixIcon: Icon(Icons.search_rounded, color: palette.primary(isDark)),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: Icon(Icons.clear_rounded, size: 20, color: palette.textSecondary(isDark)),
                  tooltip: 'Clear Search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                ),
              Tooltip(
                triggerMode: TooltipTriggerMode.tap,
                message: 'Search your schedule by medication name, dosage, delivery form, or notes.',
                child: Padding(
                  padding: const EdgeInsets.only(right: 12.0),
                  child: Icon(Icons.help_outline_rounded, size: 20, color: palette.textSecondary(isDark)),
                ),
              ),
            ],
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    final progress = _totalCount == 0 ? 0.0 : _takenCount / _totalCount;
    final filtered = _filteredMedications;

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildHamburgerDrawer(),
      backgroundColor: palette.scaffoldBg(isDark),
      appBar: AppBar(
        backgroundColor: palette.appBarBg(isDark),
        foregroundColor: palette.appBarFg(isDark),
        elevation: 1,
        toolbarHeight: 62,
        leading: IconButton(
          icon: Icon(Icons.menu_rounded, color: palette.appBarFg(isDark), size: 26),
          tooltip: 'Menu',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Text(
          'MedRemind',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.3,
            color: palette.appBarFg(isDark),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12.0),
            child: _buildSyncButton(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddMedicationDialog,
        backgroundColor: palette.primary(isDark),
        foregroundColor: palette.onPrimary(isDark),
        icon: const Icon(Icons.add, size: 28),
        label: const Text(
          'ADD MEDICATION',
          style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
        ),
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: palette.primary(isDark),
                strokeWidth: 4,
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadMedications,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _buildSearchBar(),
                  ),
                  SliverToBoxAdapter(
                    child: _buildProgressSummaryCard(progress),
                  ),
                  if (_highRiskCount > 0)
                    SliverToBoxAdapter(
                      child: _buildHighRiskOverviewNotice(),
                    ),
                  SliverToBoxAdapter(
                    child: _buildFilterBar(),
                  ),
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.done_all_rounded,
                                size: 72,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'No Medications Matching "$_searchQuery"'
                                    : 'No Medications in this View',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _searchQuery.isNotEmpty
                                    ? 'Check your search terms or tap clear to see all scheduled medications.'
                                    : 'Tap "+ ADD MEDICATION" below to add a reminder to your device.',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: isDark ? const Color(0xFF94A3B8) : Colors.grey.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              if (_searchQuery.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: palette.primary(isDark),
                                    foregroundColor: palette.onPrimary(isDark),
                                  ),
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  label: const Text('CLEAR SEARCH'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    )
                  else ...[
                    Builder(
                      builder: (context) {
                        final activeMeds = filtered
                            .where((m) => !m.isTaken && !m.isCourseFinished)
                            .toList();
                        final completedMeds = filtered
                            .where((m) => m.isTaken || m.isCourseFinished)
                            .toList();
                        final items = <Widget>[
                          ...activeMeds.map(
                            (med) => Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: MedicationCard(
                                medication: med,
                                onToggleTaken: () => _handleToggleTaken(med),
                                onEdit: () =>
                                    _showAddOrEditMedicationDialog(existing: med),
                                onSnooze: () => _handleSnooze(med),
                                onSkipToday: () => _handleSkip(med),
                                onDelete: () => _handleDelete(med),
                              ),
                            ),
                          ),
                          if (completedMeds.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      thickness: 1,
                                      color: palette.border(isDark),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                    child: Text(
                                      'COMPLETED TODAY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.0,
                                        color: palette.textSecondary(isDark),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      thickness: 1,
                                      color: palette.border(isDark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...completedMeds.map(
                              (med) => Padding(
                                padding: const EdgeInsets.only(bottom: 12.0),
                                child: MedicationCard(
                                  medication: med,
                                  onToggleTaken: () => _handleToggleTaken(med),
                                  onEdit: () =>
                                      _showAddOrEditMedicationDialog(existing: med),
                                  onSnooze: () => _handleSnooze(med),
                                  onSkipToday: () => _handleSkip(med),
                                  onDelete: () => _handleDelete(med),
                                ),
                              ),
                            ),
                          ],
                        ];
                        return SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (itemContext, index) => items[index],
                              childCount: items.length,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SliverToBoxAdapter(
                    child: SizedBox(height: 80), // Spacing for FAB
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildProgressSummaryCard(double progress) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;

    if (!_showProgressCard) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 4.0),
        child: Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            onTap: () => setState(() => _showProgressCard = true),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.accentSoft(isDark),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.border(isDark)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.show_chart_rounded, size: 14, color: palette.primary(isDark)),
                  const SizedBox(width: 4),
                  Text(
                    "Show Today's Progress",
                    style: TextStyle(
                      color: palette.textPrimary(isDark),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: palette.progressCardBg(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border(isDark), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TODAY’S PROGRESS',
                style: TextStyle(
                  color: isDark ? palette.primary(true) : Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                ),
              ),
              Row(
                children: [
                  Text(
                    '$_takenCount of $_totalCount Taken',
                    style: TextStyle(
                      color: palette.progressCardFg(isDark),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // "X" button to dismiss today's progress card
                  InkWell(
                    onTap: () => setState(() => _showProgressCard = false),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              valueColor: AlwaysStoppedAnimation<Color>(
                progress == 1.0 && _totalCount > 0
                    ? const Color(0xFF76C8B1)
                    : (isDark ? palette.primary(true) : Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            progress == 1.0 && _totalCount > 0
                ? '🌟 All medications completed for today!'
                : '${(_totalCount - _takenCount)} medication${(_totalCount - _takenCount) == 1 ? '' : 's'} remaining today.',
            style: TextStyle(
              color: palette.progressCardSubtext(isDark),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighRiskOverviewNotice() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFDC2626), width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.crisis_alert_rounded,
            color: Color(0xFFDC2626),
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'SAFETY NOTICE: $_highRiskCount High-Risk drug${_highRiskCount == 1 ? '' : 's'} (check warning labels below)',
              style: const TextStyle(
                color: Color(0xFF991B1B),
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          _buildFilterChip('All ($_totalCount)', MedicationFilter.all),
          const SizedBox(width: 6),
          _buildFilterChip('To Take (${_totalCount - _takenCount})', MedicationFilter.remaining),
          const SizedBox(width: 6),
          _buildFilterChip('Completed ($_takenCount)', MedicationFilter.taken),
          const SizedBox(width: 6),
          _buildFilterChip(
            '⚠️ High-Risk ($_highRiskCount)',
            MedicationFilter.highRisk,
            isWarningChip: true,
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, MedicationFilter filter, {bool isWarningChip = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = ThemeController.instance.palette;
    final isSelected = _currentFilter == filter;

    Color bg;
    Color border;
    Color text;

    if (isSelected) {
      if (isWarningChip) {
        bg = const Color(0xFFDC244B);
        border = const Color(0xFFAF1D3C);
        text = Colors.white;
      } else {
        bg = palette.primary(isDark);
        border = palette.primary(isDark);
        text = palette.onPrimary(isDark);
      }
    } else {
      bg = palette.surfaceCard(isDark);
      border = isWarningChip
          ? const Color(0xFFDC244B).withValues(alpha: 0.5)
          : palette.border(isDark);
      text = isWarningChip
          ? (isDark ? const Color(0xFFEA5E7B) : const Color(0xFFAF1D3C))
          : palette.textSecondary(isDark);
    }

    return InkWell(
      onTap: () {
        setState(() {
          _currentFilter = filter;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border, width: 1.5),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: text,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}