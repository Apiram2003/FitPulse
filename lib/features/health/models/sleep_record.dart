import 'package:cloud_firestore/cloud_firestore.dart';

/// Strongly typed model aligned with `users/{uid}/sleep_records/{recordId}`.
class SleepRecord {
  const SleepRecord({
    required this.recordId,
    required this.bedtime,
    required this.wakeUpTime,
    required this.sleepDate,
    required this.awakeDurationMinutes,
    required this.sleepDurationMinutes,
    this.sleepQuality,
    this.notes,
    this.createdAt,
    this.updatedAt,
    this.hasPendingWrites = false,
    this.isFromCache = false,
  });

  final String recordId;
  final DateTime bedtime;
  final DateTime wakeUpTime;
  final String sleepDate;
  final int awakeDurationMinutes;
  final int sleepDurationMinutes;
  final int? sleepQuality;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasPendingWrites;
  final bool isFromCache;

  factory SleepRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final bedtimeTs = data['bedtime'] as Timestamp?;
    final wakeUpTs = data['wakeUpTime'] as Timestamp?;
    final createdTs = data['createdAt'] as Timestamp?;
    final updatedTs = data['updatedAt'] as Timestamp?;

    return SleepRecord(
      recordId: (data['recordId'] as String?) ?? doc.id,
      bedtime: (bedtimeTs?.toDate() ?? DateTime.now()).toLocal(),
      wakeUpTime: (wakeUpTs?.toDate() ?? DateTime.now()).toLocal(),
      sleepDate: (data['sleepDate'] as String?) ?? '',
      awakeDurationMinutes: (data['awakeDurationMinutes'] as num?)?.toInt() ?? 0,
      sleepDurationMinutes: (data['sleepDurationMinutes'] as num?)?.toInt() ?? 1,
      sleepQuality: (data['sleepQuality'] as num?)?.toInt(),
      notes: data['notes'] as String?,
      createdAt: createdTs?.toDate().toLocal(),
      updatedAt: updatedTs?.toDate().toLocal(),
      hasPendingWrites: doc.metadata.hasPendingWrites,
      isFromCache: doc.metadata.isFromCache,
    );
  }

  Map<String, dynamic> toCreateMap() => {
    'recordId': recordId,
    'bedtime': Timestamp.fromDate(bedtime.toUtc()),
    'wakeUpTime': Timestamp.fromDate(wakeUpTime.toUtc()),
    'sleepDate': sleepDate,
    'awakeDurationMinutes': awakeDurationMinutes,
    'sleepDurationMinutes': sleepDurationMinutes,
    'sleepQuality': sleepQuality,
    'notes': (notes == null || notes!.trim().isEmpty) ? null : notes!.trim(),
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toUpdateMap() => {
    'recordId': recordId,
    'bedtime': Timestamp.fromDate(bedtime.toUtc()),
    'wakeUpTime': Timestamp.fromDate(wakeUpTime.toUtc()),
    'sleepDate': sleepDate,
    'awakeDurationMinutes': awakeDurationMinutes,
    'sleepDurationMinutes': sleepDurationMinutes,
    'sleepQuality': sleepQuality,
    'notes': (notes == null || notes!.trim().isEmpty) ? null : notes!.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  SleepRecord copyWith({
    String? recordId,
    DateTime? bedtime,
    DateTime? wakeUpTime,
    String? sleepDate,
    int? awakeDurationMinutes,
    int? sleepDurationMinutes,
    int? sleepQuality,
    bool clearSleepQuality = false,
    String? notes,
    bool clearNotes = false,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? hasPendingWrites,
    bool? isFromCache,
  }) {
    return SleepRecord(
      recordId: recordId ?? this.recordId,
      bedtime: bedtime ?? this.bedtime,
      wakeUpTime: wakeUpTime ?? this.wakeUpTime,
      sleepDate: sleepDate ?? this.sleepDate,
      awakeDurationMinutes: awakeDurationMinutes ?? this.awakeDurationMinutes,
      sleepDurationMinutes: sleepDurationMinutes ?? this.sleepDurationMinutes,
      sleepQuality: clearSleepQuality
          ? null
          : (sleepQuality ?? this.sleepQuality),
      notes: clearNotes ? null : (notes ?? this.notes),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      hasPendingWrites: hasPendingWrites ?? this.hasPendingWrites,
      isFromCache: isFromCache ?? this.isFromCache,
    );
  }
}
