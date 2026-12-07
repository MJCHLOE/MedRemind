import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import '../models/adherence_log.dart';
import '../models/emergency_profile.dart';
import '../models/medication.dart';
import '../services/notification_service.dart';

/// SQLite Database Helper for MedRemind.
/// Implements full offline-first CRUD operations for [Medication] records,
/// strictly enforcing local mutation timestamps (`updatedAt`) and un-synced status flags (`isSynced = false`).
class DatabaseHelper {
  static String databaseName = 'medremind.db';
  static const int _databaseVersion = 2;
  static const String tableMedications = 'medications';
  static const String tableHydration = 'daily_hydration';
  static const String tableEmergencyProfile = 'emergency_profile';
  static const String tableAppSettings = 'app_settings';
  static const String tableAdherenceLogs = 'adherence_logs';

  // Adherence Log Column definitions
  static const String columnLogId = 'id';
  static const String columnLogMedicationId = 'medicationId';
  static const String columnLogMedicationName = 'medicationName';
  static const String columnLogAction = 'action';
  static const String columnLogTimestamp = 'timestamp';
  static const String columnLogScheduledTime = 'scheduledTime';

  // App Settings Column definitions
  static const String columnSettingKey = 'key';
  static const String columnSettingValue = 'value';

  // Medication Column definitions
  static const String columnId = 'id';
  static const String columnName = 'name';
  static const String columnDosage = 'dosage';
  static const String columnScheduledTime = 'scheduledTime';
  static const String columnInstructions = 'instructions';
  static const String columnCategory = 'category';
  static const String columnIsTaken = 'isTaken';
  static const String columnUpdatedAt = 'updatedAt';
  static const String columnIsSynced = 'isSynced';
  static const String columnCustomWarning = 'customWarning';
  static const String columnEmergencySafetyInfo = 'emergencySafetyInfo';
  static const String columnLastTakenDate = 'lastTakenDate';
  static const String columnRemainingDoses = 'remainingDoses';

  // Hydration Column definitions
  static const String columnHydrationDate = 'date';
  static const String columnGlassesDrunk = 'glassesDrunk';
  static const String columnTotalMl = 'totalMl';

  // Emergency Profile Column definitions
  static const String columnProfileId = 'id';
  static const String columnProfileName = 'name';
  static const String columnProfileBloodType = 'bloodType';
  static const String columnProfileAllergies = 'allergies';
  static const String columnProfileEmergencyContactName = 'emergencyContactName';
  static const String columnProfileUpdatedAt = 'updatedAt';

  // Singleton instance
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();
  factory DatabaseHelper() => instance;

  static Database? _database;

  /// Returns the existing Database instance or initializes a new one.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initializes the SQLite database.
  /// Automatically wires `sqflite_common_ffi` if running on Windows, Linux, or macOS.
  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    } else if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (databaseName == inMemoryDatabasePath) {
      path = inMemoryDatabasePath;
    } else if (kIsWeb) {
      path = databaseName;
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, databaseName);
    }

    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static bool _tablesEnsured = false;

  /// Closes and resets the singleton database instance (convenient for testing isolation).
  Future<void> resetForTesting({String? dbName}) async {
    _tablesEnsured = false;
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
    if (dbName != null) {
      databaseName = dbName;
    }
  }

  /// Initializes the database tables schema.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableMedications (
        $columnId TEXT PRIMARY KEY,
        $columnName TEXT NOT NULL,
        $columnDosage TEXT NOT NULL,
        $columnScheduledTime TEXT NOT NULL,
        $columnInstructions TEXT NOT NULL,
        $columnCategory TEXT NOT NULL,
        $columnIsTaken INTEGER NOT NULL DEFAULT 0,
        $columnUpdatedAt INTEGER NOT NULL,
        $columnIsSynced INTEGER NOT NULL DEFAULT 0,
        $columnCustomWarning TEXT,
        $columnEmergencySafetyInfo TEXT,
        $columnLastTakenDate TEXT,
        $columnRemainingDoses INTEGER
      )
    ''');

    await _ensureHydrationTable(db);
    await _ensureEmergencyProfileTable(db);
    await _ensureAppSettingsTable(db);
    await _ensureAdherenceLogsTable(db);
  }

  /// Migrates older database schemas forward safely.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _ensureMedicationColumns(db);
    await _ensureHydrationTable(db);
    await _ensureEmergencyProfileTable(db);
    await _ensureAppSettingsTable(db);
    await _ensureAdherenceLogsTable(db);
  }

  /// Ensures newer medication columns exist on migrated SQLite databases.
  Future<void> _ensureMedicationColumns(Database db) async {
    try {
      await db.execute(
          'ALTER TABLE $tableMedications ADD COLUMN $columnEmergencySafetyInfo TEXT');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE $tableMedications ADD COLUMN $columnLastTakenDate TEXT');
    } catch (_) {}
    try {
      await db.execute(
          'ALTER TABLE $tableMedications ADD COLUMN $columnRemainingDoses INTEGER');
    } catch (_) {}
  }

  /// Ensures the adherence logs table exists.
  Future<void> _ensureAdherenceLogsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableAdherenceLogs (
        $columnLogId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnLogMedicationId TEXT NOT NULL,
        $columnLogMedicationName TEXT NOT NULL,
        $columnLogAction TEXT NOT NULL,
        $columnLogTimestamp INTEGER NOT NULL,
        $columnLogScheduledTime TEXT
      )
    ''');
  }

  /// Ensures the settings key-value table exists.
  Future<void> _ensureAppSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableAppSettings (
        $columnSettingKey TEXT PRIMARY KEY,
        $columnSettingValue TEXT NOT NULL
      )
    ''');
  }

  /// Ensures the hydration table exists even if migrated from an earlier SQLite version.
  Future<void> _ensureHydrationTable(Database db) async {
    if (_tablesEnsured) return;
    await _ensureMedicationColumns(db);
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableHydration (
        $columnHydrationDate TEXT PRIMARY KEY,
        $columnGlassesDrunk INTEGER NOT NULL,
        $columnTotalMl INTEGER
      )
    ''');
    try {
      await db.execute(
          'ALTER TABLE $tableHydration ADD COLUMN $columnTotalMl INTEGER');
    } catch (_) {}
  }

  /// Ensures the emergency profile table exists even if migrated from an earlier SQLite version.
  Future<void> _ensureEmergencyProfileTable(Database db) async {
    if (_tablesEnsured) return;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tableEmergencyProfile (
        $columnProfileId INTEGER PRIMARY KEY,
        $columnProfileName TEXT NOT NULL,
        $columnProfileBloodType TEXT NOT NULL,
        $columnProfileAllergies TEXT NOT NULL,
        $columnProfileEmergencyContactName TEXT NOT NULL,
        $columnProfileUpdatedAt INTEGER NOT NULL
      )
    ''');
    _tablesEnsured = true;
  }

  /// Inserts a new medication record into SQLite.
  /// 
  /// CRITICAL REQUIREMENT:
  /// Automatically sets `updatedAt` to the current Unix timestamp (milliseconds)
  /// and `isSynced` to `false` (0) so local mutations are tracked for future sync.
  Future<int> insertMedication(Medication medication) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    // Clone medication with enforced offline-first values
    final map = medication.toMap();
    map[columnUpdatedAt] = now;
    map[columnIsSynced] = 0; // false in SQLite integer representation

    final result = await db.insert(
      tableMedications,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    // Call scheduleMedicationAlarm immediately after successful SQLite insertion
    try {
      final insertedMed = medication.copyWith(
        updatedAt: now,
        isSynced: false,
      );
      await NotificationService.instance.scheduleMedicationAlarm(insertedMed);
    } catch (e) {
      debugPrint('Notification scheduling skipped/failed: $e');
    }

    return result;
  }

  /// Updates an existing medication record in SQLite.
  /// 
  /// CRITICAL REQUIREMENT:
  /// Automatically sets `updatedAt` to the current Unix timestamp (milliseconds)
  /// and `isSynced` to `false` (0) to mark this record as modified and pending remote sync.
  Future<int> updateMedication(Medication medication) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;

    final map = medication.toMap();
    map[columnUpdatedAt] = now;
    map[columnIsSynced] = 0; // false in SQLite integer representation

    final result = await db.update(
      tableMedications,
      map,
      where: '$columnId = ?',
      whereArgs: [medication.id],
    );

    // Reschedule or update recurring local notification for the medication
    try {
      if (medication.isCourseFinished) {
        await NotificationService.instance.cancelMedicationAlarm(medication.id);
      } else {
        await NotificationService.instance.scheduleMedicationAlarm(
          medication,
          forNextOccurrence: medication.isTaken,
        );
      }
    } catch (e) {
      debugPrint('Notification rescheduling on update skipped/failed: $e');
    }

    return result;
  }

  /// Resets medications whose `lastTakenDate` is not today back to `isTaken = false`
  /// unless their course is finished (`remainingDoses == 0`), keeping daily meds reusable.
  Future<void> resetMedicationsForNewDay() async {
    final db = await database;
    await _ensureMedicationColumns(db);
    final today = Medication.todayDateKey();
    final meds = await getAllMedications();
    final now = DateTime.now().millisecondsSinceEpoch;

    for (final med in meds) {
      if (med.isTaken && !med.isCourseFinished && med.lastTakenDate != today) {
        await db.update(
          tableMedications,
          {
            columnIsTaken: 0,
            columnUpdatedAt: now,
            columnIsSynced: 0,
          },
          where: '$columnId = ?',
          whereArgs: [med.id],
        );
        try {
          await NotificationService.instance.scheduleMedicationAlarm(
            med.copyWith(isTaken: false),
          );
        } catch (_) {}
      }
    }
  }

  /// Deletes a medication record by its unique ID.
  Future<int> deleteMedication(String id) async {
    final db = await database;
    final result = await db.delete(
      tableMedications,
      where: '$columnId = ?',
      whereArgs: [id],
    );

    // Cancel offline alarm when medication record is deleted
    try {
      await NotificationService.instance.cancelMedicationAlarm(id);
    } catch (_) {}

    return result;
  }

  /// Fetches all medication records from the SQLite database.
  Future<List<Medication>> getAllMedications() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableMedications,
      orderBy: '$columnScheduledTime ASC',
    );

    if (maps.isEmpty) {
      return [];
    }

    return maps.map((map) => Medication.fromMap(map)).toList();
  }

  /// Fetches a single medication by its ID.
  Future<Medication?> getMedicationById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      tableMedications,
      where: '$columnId = ?',
      whereArgs: [id],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return Medication.fromMap(maps.first);
    }
    return null;
  }

  /// Purges built-in mock/demo medications from SQLite so user tests their own schedules.
  Future<void> cleanMockMedications() async {
    final db = await database;
    await db.delete(
      tableMedications,
      where: "$columnId IN ('med_001', 'med_002', 'med_003', 'med_004', 'med_005', 'med_006')",
    );
  }

  /// Seeds initial medication data if the table is currently empty.
  /// Convenient for testing.
  Future<void> seedIfEmpty(List<Medication> initialList) async {
    if (initialList.isEmpty) return;
    final existing = await getAllMedications();
    if (existing.isEmpty) {
      for (final med in initialList) {
        await insertMedication(med);
      }
    } else {
      // Ensure all un-taken medications have active scheduled alarms
      for (final med in existing) {
        if (!med.isTaken) {
          try {
            await NotificationService.instance.scheduleMedicationAlarm(med);
          } catch (_) {}
        }
      }
    }
  }

  /// Helper to mark records as synced when cloud synchronization finishes.
  Future<int> markAsSynced(String id) async {
    final db = await database;
    return await db.update(
      tableMedications,
      {columnIsSynced: 1},
      where: '$columnId = ?',
      whereArgs: [id],
    );
  }

  /// Upserts a medication fetched from Firebase Cloud Firestore directly into SQLite
  /// with `isSynced = 1` (true) while preserving its remote `updatedAt` timestamp.
  Future<int> upsertSyncedMedication(Medication medication) async {
    final db = await database;
    final map = medication.toMap();
    map[columnIsSynced] = 1;

    final result = await db.insert(
      tableMedications,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    try {
      if (medication.isCourseFinished) {
        await NotificationService.instance.cancelMedicationAlarm(medication.id);
      } else {
        await NotificationService.instance.scheduleMedicationAlarm(
          medication.copyWith(isSynced: true),
          forNextOccurrence: medication.isTaken,
        );
      }
    } catch (_) {}

    return result;
  }

  /// Fetches the glasses of water drunk for a given date (defaults to today 'YYYY-MM-DD').
  Future<int> getHydrationGlasses({String? date}) async {
    final db = await database;
    await _ensureHydrationTable(db);
    final targetDate = date ?? _getTodayKey();

    final List<Map<String, dynamic>> maps = await db.query(
      tableHydration,
      where: '$columnHydrationDate = ?',
      whereArgs: [targetDate],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return (maps.first[columnGlassesDrunk] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  /// Sets and persists the glasses of water drunk for a given date (defaults to today 'YYYY-MM-DD').
  Future<void> setHydrationGlasses(int glasses, {String? date}) async {
    final db = await database;
    await _ensureHydrationTable(db);
    final targetDate = date ?? _getTodayKey();

    await db.insert(
      tableHydration,
      {
        columnHydrationDate: targetDate,
        columnGlassesDrunk: glasses,
        columnTotalMl: glasses * 250,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Fetches total water volume in milliliters for a given date (defaults to today 'YYYY-MM-DD').
  Future<int> getHydrationMl({String? date}) async {
    final db = await database;
    await _ensureHydrationTable(db);
    final targetDate = date ?? _getTodayKey();

    final List<Map<String, dynamic>> maps = await db.query(
      tableHydration,
      where: '$columnHydrationDate = ?',
      whereArgs: [targetDate],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      final totalMl = (maps.first[columnTotalMl] as num?)?.toInt();
      if (totalMl != null) return totalMl;
      final glasses = (maps.first[columnGlassesDrunk] as num?)?.toInt() ?? 0;
      return glasses * 250;
    }
    return 0;
  }

  /// Sets and persists total water volume in milliliters for a given date.
  Future<void> setHydrationMl(int ml, {String? date}) async {
    final db = await database;
    await _ensureHydrationTable(db);
    final targetDate = date ?? _getTodayKey();
    final clamped = ml.clamp(0, 10000);

    await db.insert(
      tableHydration,
      {
        columnHydrationDate: targetDate,
        columnGlassesDrunk: (clamped / 250).round(),
        columnTotalMl: clamped,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Adds [deltaMl] to today's total milliliters and returns the updated total.
  Future<int> addHydrationMl(int deltaMl, {String? date}) async {
    final current = await getHydrationMl(date: date);
    final updated = (current + deltaMl).clamp(0, 10000);
    await setHydrationMl(updated, date: date);
    return updated;
  }

  /// Fetches saved hydration container and unit size preferences.
  Future<Map<String, dynamic>> getHydrationPreferences() async {
    final db = await database;
    await _ensureAppSettingsTable(db);

    final List<Map<String, dynamic>> maps = await db.query(tableAppSettings);
    final settingsMap = {
      for (var row in maps)
        row[columnSettingKey] as String: row[columnSettingValue] as String
    };

    return {
      'containerType': settingsMap['hydration_container_type'] ?? 'glass',
      'targetGlasses':
          int.tryParse(settingsMap['hydration_target_glasses'] ?? '8') ?? 8,
      'bottleSizeMl':
          int.tryParse(settingsMap['hydration_bottle_size_ml'] ?? '500') ?? 500,
      'tumblerSizeMl':
          int.tryParse(settingsMap['hydration_tumbler_size_ml'] ?? '1000') ??
              1000,
    };
  }

  /// Persists hydration container and unit size preferences.
  Future<void> setHydrationPreferences({
    required String containerType,
    required int targetGlasses,
    required int bottleSizeMl,
    required int tumblerSizeMl,
  }) async {
    final db = await database;
    await _ensureAppSettingsTable(db);

    await db.insert(
      tableAppSettings,
      {
        columnSettingKey: 'hydration_container_type',
        columnSettingValue: containerType,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {
        columnSettingKey: 'hydration_target_glasses',
        columnSettingValue: targetGlasses.toString(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {
        columnSettingKey: 'hydration_bottle_size_ml',
        columnSettingValue: bottleSizeMl.toString(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {
        columnSettingKey: 'hydration_tumbler_size_ml',
        columnSettingValue: tumblerSizeMl.toString(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Increments today's glasses count by [amount] and returns the updated total.
  Future<int> incrementHydrationGlasses({int amount = 1, String? date}) async {
    final current = await getHydrationGlasses(date: date);
    final newCount = (current + amount).clamp(0, 30);
    await setHydrationGlasses(newCount, date: date);
    return newCount;
  }

  /// Fetches hydration reminder settings from SQLite app_settings.
  Future<Map<String, dynamic>> getHydrationReminderSettings() async {
    final db = await database;
    await _ensureAppSettingsTable(db);

    final List<Map<String, dynamic>> maps = await db.query(tableAppSettings);
    final settingsMap = {for (var row in maps) row[columnSettingKey] as String: row[columnSettingValue] as String};

    final bool enabled = (settingsMap['hydration_reminders_enabled'] ?? 'false') == 'true';
    final int intervalHours = int.tryParse(settingsMap['hydration_reminder_interval'] ?? '2') ?? 2;
    final int startHour = int.tryParse(settingsMap['hydration_window_start'] ?? '8') ?? 8;
    final int endHour = int.tryParse(settingsMap['hydration_window_end'] ?? '20') ?? 20;

    return {
      'enabled': enabled,
      'intervalHours': intervalHours,
      'startHour': startHour,
      'endHour': endHour,
    };
  }

  /// Persists hydration reminder settings to SQLite and updates scheduled alarms.
  Future<void> setHydrationReminderSettings({
    required bool enabled,
    required int intervalHours,
    int startHour = 8,
    int endHour = 20,
  }) async {
    final db = await database;
    await _ensureAppSettingsTable(db);

    await db.insert(
      tableAppSettings,
      {columnSettingKey: 'hydration_reminders_enabled', columnSettingValue: enabled.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {columnSettingKey: 'hydration_reminder_interval', columnSettingValue: intervalHours.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {columnSettingKey: 'hydration_window_start', columnSettingValue: startHour.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await db.insert(
      tableAppSettings,
      {columnSettingKey: 'hydration_window_end', columnSettingValue: endHour.toString()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    if (enabled) {
      await NotificationService.instance.scheduleHydrationReminders();
    } else {
      await NotificationService.instance.cancelHydrationReminders();
    }
  }

  String _getTodayKey() {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    return '${now.year}-$month-$day';
  }

  // ==========================================
  // Emergency Profile Methods (Single Profile)
  // ==========================================

  /// Fetches the user's single emergency profile from SQLite.
  /// Returns null if no profile has been saved yet.
  Future<EmergencyProfile?> getEmergencyProfile() async {
    final db = await database;
    await _ensureEmergencyProfileTable(db);

    final List<Map<String, dynamic>> maps = await db.query(
      tableEmergencyProfile,
      where: '$columnProfileId = ?',
      whereArgs: [EmergencyProfile.singletonId],
      limit: 1,
    );

    if (maps.isNotEmpty) {
      return EmergencyProfile.fromMap(maps.first);
    }
    return null;
  }

  /// Inserts a new emergency profile record into SQLite with a fresh Unix timestamp.
  Future<int> insertEmergencyProfile(EmergencyProfile profile) async {
    final db = await database;
    await _ensureEmergencyProfileTable(db);
    final now = DateTime.now().millisecondsSinceEpoch;

    final map = profile.toMap();
    map[columnProfileId] = EmergencyProfile.singletonId;
    map[columnProfileUpdatedAt] = now;

    return await db.insert(
      tableEmergencyProfile,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Updates the single emergency profile in SQLite using an SQL UPDATE command,
  /// generating a new `updatedAt` Unix timestamp for offline-first sync tracking.
  Future<int> updateEmergencyProfile(EmergencyProfile profile) async {
    final db = await database;
    await _ensureEmergencyProfileTable(db);
    final now = DateTime.now().millisecondsSinceEpoch;

    final map = profile.toMap();
    map[columnProfileId] = EmergencyProfile.singletonId;
    map[columnProfileUpdatedAt] = now;

    return await db.update(
      tableEmergencyProfile,
      map,
      where: '$columnProfileId = ?',
      whereArgs: [EmergencyProfile.singletonId],
    );
  }

  /// Helper to insert or update the emergency profile.
  /// Uses SQLite replace algorithm to insert or update the single profile.
  Future<int> saveEmergencyProfile(EmergencyProfile profile) async {
    return await insertEmergencyProfile(profile);
  }

  /// Deletes the emergency profile (useful for testing or profile reset).
  Future<int> deleteEmergencyProfile() async {
    final db = await database;
    await _ensureEmergencyProfileTable(db);
    return await db.delete(
      tableEmergencyProfile,
      where: '$columnProfileId = ?',
      whereArgs: [EmergencyProfile.singletonId],
    );
  }

  /// Closes the database connection.
  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }

  // ==========================================
  // App Settings Key-Value Methods
  // ==========================================

  /// Reads a string setting by key from SQLite `app_settings`.
  Future<String?> getAppSetting(String key) async {
    final db = await database;
    await _ensureAppSettingsTable(db);
    final List<Map<String, dynamic>> maps = await db.query(
      tableAppSettings,
      where: '$columnSettingKey = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return maps.first[columnSettingValue] as String?;
    }
    return null;
  }

  /// Saves a string setting by key into SQLite `app_settings`.
  Future<void> setAppSetting(String key, String value) async {
    final db = await database;
    await _ensureAppSettingsTable(db);
    await db.insert(
      tableAppSettings,
      {
        columnSettingKey: key,
        columnSettingValue: value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ==========================================
  // Adherence History Log Methods
  // ==========================================

  /// Inserts a new adherence log record (taken, snoozed, skipped).
  Future<int> insertAdherenceLog(AdherenceLog log) async {
    final db = await database;
    await _ensureAdherenceLogsTable(db);
    return await db.insert(tableAdherenceLogs, log.toMap());
  }

  /// Fetches all adherence history logs, ordered from newest to oldest.
  Future<List<AdherenceLog>> getAllAdherenceLogs({int limit = 50}) async {
    final db = await database;
    await _ensureAdherenceLogsTable(db);
    final List<Map<String, dynamic>> maps = await db.query(
      tableAdherenceLogs,
      orderBy: '$columnLogTimestamp DESC',
      limit: limit,
    );
    return maps.map((m) => AdherenceLog.fromMap(m)).toList();
  }
}

