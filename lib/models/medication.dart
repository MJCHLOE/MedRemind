import 'dart:convert';

/// Represents a medication entry in the MedRemind application.
/// Built with offline-first support including synchronization flags
/// and timestamps for conflict resolution.
class Medication {
  final String id;
  final String name;
  final String dosage;
  final String scheduledTime;
  final String instructions;
  final String category; // e.g. "Morning", "Afternoon", "Evening", "Night"
  final bool isTaken;
  
  /// Epoch timestamp (in milliseconds) tracking when this record was last modified.
  /// Essential for offline-first local storage and sync conflict resolution.
  final int updatedAt;

  /// Flag indicating whether this record has been synced to the remote server/cloud.
  /// Used by local storage (e.g., SQLite / Hive) to query unsynced mutations.
  final bool isSynced;

  /// Optional custom high-risk warning message if applicable.
  final String? customWarning;

  /// Emergency safety and overdose warning information (e.g., maximum daily limits,
  /// clinical emergency protocols, and toxicity warnings).
  final String? emergencySafetyInfo;

  /// Local calendar date (YYYY-MM-DD) when the medication was last taken or skipped.
  final String? lastTakenDate;

  /// Optional total remaining doses/tablets for short courses (`null` = ongoing daily).
  final int? remainingDoses;

  const Medication({
    required this.id,
    required this.name,
    required this.dosage,
    required this.scheduledTime,
    required this.instructions,
    this.category = 'Daily',
    this.isTaken = false,
    required this.updatedAt,
    this.isSynced = false,
    this.customWarning,
    this.emergencySafetyInfo,
    this.lastTakenDate,
    this.remainingDoses,
  });

  /// Returns a YYYY-MM-DD date key in local time (defaults to today).
  static String todayDateKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  /// True when this medication has a finite course that has reached 0 remaining doses.
  bool get isCourseFinished => remainingDoses != null && remainingDoses! <= 0;

  /// Strict hardcoded list of known high-risk drug keywords (case-insensitive).
  static const List<String> highRiskKeywords = [
    'ibuprofen',
    'alaxan',
    'medicol',
    'mefenamic acid',
    'mefenamic',
    'aspirin',
    'tramadol',
    'diphenhydramine',
    'benadryl',
    'oxycodone',
    'hydrocodone',
    'morphine',
    'codeine',
    'fentanyl',
    'methadone',
    'warfarin',
    'coumadin',
    'enoxaparin',
    'lovenox',
    'digoxin',
    'insulin',
    'lithium',
    'painkiller',
    'painkillers',
  ];

  /// Checks strictly if a drug name matches the hardcoded high-risk list.
  static bool isHighRiskDrugName(String drugName) {
    final lowerName = drugName.toLowerCase();
    return highRiskKeywords.any((keyword) => lowerName.contains(keyword));
  }

  /// Checks if the medication matches the strict hardcoded high-risk drug list.
  /// Decoupled from optional notes, instructions, and legacy safety fields.
  bool get isHighRisk => isHighRiskDrugName(name);

  /// Returns a specific clinical safety warning message for high-risk medications.
  String get overdoseWarning {
    final lowerName = name.toLowerCase();
    if (lowerName.contains('ibuprofen') ||
        lowerName.contains('mefenamic') ||
        lowerName.contains('aspirin') ||
        lowerName.contains('alaxan') ||
        lowerName.contains('medicol')) {
      return 'NSAID SAFETY WARNING: Always take with food. Overdose increases risk of stomach bleeding, kidney injury, and cardiovascular events.';
    } else if (lowerName.contains('diphenhydramine') ||
        lowerName.contains('benadryl')) {
      return 'SEDATIVE & ANTICHOLINERGIC ALERT: Causes marked drowsiness. Do not exceed 300 mg in 24 hours; avoid driving or combining with sedatives.';
    } else if (lowerName.contains('painkiller') ||
        lowerName.contains('oxycodone') ||
        lowerName.contains('hydrocodone') ||
        lowerName.contains('codeine') ||
        lowerName.contains('tramadol') ||
        lowerName.contains('morphine') ||
        lowerName.contains('fentanyl') ||
        lowerName.contains('methadone')) {
      return 'STRICT OVERDOSE WARNING: High risk of severe respiratory depression, coma, addiction, and fatal overdose. Strictly adhere to schedule. Never take extra doses.';
    } else if (lowerName.contains('warfarin') || lowerName.contains('coumadin')) {
      return 'HIGH OVERDOSE BLEEDING RISK: Narrow therapeutic index. Overdose causes fatal internal hemorrhage. Strictly follow prescribed dosage and INR monitoring.';
    } else if (lowerName.contains('digoxin')) {
      return 'CRITICAL TOXICITY RISK: Narrow therapeutic window. Overdose causes lethal cardiac arrhythmias, nausea, vomiting, and visual halos.';
    } else if (lowerName.contains('insulin')) {
      return 'CRITICAL HYPOGLYCEMIA RISK: Overdose causes life-threatening hypoglycemia, loss of consciousness, and seizures. Measure blood glucose before administering.';
    }

    return 'OVERDOSE RISK: Strictly adhere to prescribed dosage. Consult doctor immediately or call Poison Control if double-dosed.';
  }

  /// Creates a copy of this Medication with modified fields.
  /// Automatically updates `updatedAt` to the current timestamp if not specified.
  Medication copyWith({
    String? id,
    String? name,
    String? dosage,
    String? scheduledTime,
    String? instructions,
    String? category,
    bool? isTaken,
    int? updatedAt,
    bool? isSynced,
    String? customWarning,
    String? emergencySafetyInfo,
    String? lastTakenDate,
    int? remainingDoses,
    bool clearLastTakenDate = false,
    bool clearRemainingDoses = false,
  }) {
    return Medication(
      id: id ?? this.id,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      instructions: instructions ?? this.instructions,
      category: category ?? this.category,
      isTaken: isTaken ?? this.isTaken,
      updatedAt: updatedAt ?? DateTime.now().millisecondsSinceEpoch,
      isSynced: isSynced ?? this.isSynced,
      customWarning: customWarning ?? this.customWarning,
      emergencySafetyInfo: emergencySafetyInfo ?? this.emergencySafetyInfo,
      lastTakenDate:
          clearLastTakenDate ? null : (lastTakenDate ?? this.lastTakenDate),
      remainingDoses:
          clearRemainingDoses ? null : (remainingDoses ?? this.remainingDoses),
    );
  }

  /// Converts this Medication instance into a Map suitable for SQLite, Hive, or JSON.
  Map<String, dynamic> toMap() {
    final warning = emergencySafetyInfo ?? customWarning;
    return {
      'id': id,
      'name': name,
      'dosage': dosage,
      'scheduledTime': scheduledTime,
      'instructions': instructions,
      'category': category,
      'isTaken': isTaken ? 1 : 0, // SQLite compatibility
      'updatedAt': updatedAt,
      'isSynced': isSynced ? 1 : 0, // SQLite compatibility
      'customWarning': warning,
      'emergencySafetyInfo': warning,
      'lastTakenDate': lastTakenDate,
      'remainingDoses': remainingDoses,
    };
  }

  /// Creates a Medication instance from a Map (e.g. from SQLite or REST API response).
  factory Medication.fromMap(Map<String, dynamic> map) {
    final safetyInfo = (map['emergencySafetyInfo'] as String?) ??
        (map['customWarning'] as String?);
    return Medication(
      id: map['id'] as String,
      name: map['name'] as String,
      dosage: map['dosage'] as String,
      scheduledTime: map['scheduledTime'] as String,
      instructions: map['instructions'] as String,
      category: (map['category'] as String?) ?? 'Daily',
      isTaken: map['isTaken'] is int
          ? (map['isTaken'] as int) == 1
          : (map['isTaken'] as bool? ?? false),
      updatedAt: (map['updatedAt'] as num).toInt(),
      isSynced: map['isSynced'] is int
          ? (map['isSynced'] as int) == 1
          : (map['isSynced'] as bool? ?? false),
      customWarning: safetyInfo,
      emergencySafetyInfo: safetyInfo,
      lastTakenDate: map['lastTakenDate'] as String?,
      remainingDoses: (map['remainingDoses'] as num?)?.toInt(),
    );
  }

  /// Serializes to JSON string.
  String toJson() => json.encode(toMap());

  /// Deserializes from JSON string.
  factory Medication.fromJson(String source) =>
      Medication.fromMap(json.decode(source) as Map<String, dynamic>);

  @override
  String toString() {
    return 'Medication(id: $id, name: $name, dosage: $dosage, isTaken: $isTaken, updatedAt: $updatedAt, isSynced: $isSynced, isHighRisk: $isHighRisk, lastTakenDate: $lastTakenDate, remainingDoses: $remainingDoses)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Medication &&
        other.id == id &&
        other.name == name &&
        other.dosage == dosage &&
        other.scheduledTime == scheduledTime &&
        other.instructions == instructions &&
        other.category == category &&
        other.isTaken == isTaken &&
        other.updatedAt == updatedAt &&
        other.isSynced == isSynced &&
        other.lastTakenDate == lastTakenDate &&
        other.remainingDoses == remainingDoses &&
        (other.emergencySafetyInfo == emergencySafetyInfo ||
            other.customWarning == customWarning);
  }

  @override
  int get hashCode {
    return Object.hash(
      id,
      name,
      dosage,
      scheduledTime,
      instructions,
      category,
      isTaken,
      updatedAt,
      isSynced,
      lastTakenDate,
      remainingDoses,
      emergencySafetyInfo ?? customWarning,
    );
  }
}

