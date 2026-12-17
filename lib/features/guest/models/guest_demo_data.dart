class GuestDemoSummary {
  const GuestDemoSummary({
    required this.sampleUserName,
    required this.weeklyWorkoutsCompleted,
    required this.weeklyWorkoutTarget,
    required this.dailyCaloriesKcal,
    required this.dailyCalorieTargetKcal,
    required this.dailyWaterMl,
    required this.dailyWaterTargetMl,
    required this.lastSleepMinutes,
    required this.sleepTargetMinutes,
    required this.latestWeightKg,
    required this.sampleHeightCm,
  });

  factory GuestDemoSummary.fromJson(Map<String, dynamic> json) {
    return GuestDemoSummary(
      sampleUserName: json['sampleUserName'] as String? ?? 'Guest Preview',
      weeklyWorkoutsCompleted:
          (json['weeklyWorkoutsCompleted'] as num?)?.toInt() ?? 0,
      weeklyWorkoutTarget: (json['weeklyWorkoutTarget'] as num?)?.toInt() ?? 0,
      dailyCaloriesKcal: (json['dailyCaloriesKcal'] as num?)?.toDouble() ?? 0,
      dailyCalorieTargetKcal:
          (json['dailyCalorieTargetKcal'] as num?)?.toDouble() ?? 0,
      dailyWaterMl: (json['dailyWaterMl'] as num?)?.toInt() ?? 0,
      dailyWaterTargetMl: (json['dailyWaterTargetMl'] as num?)?.toInt() ?? 0,
      lastSleepMinutes: (json['lastSleepMinutes'] as num?)?.toInt() ?? 0,
      sleepTargetMinutes: (json['sleepTargetMinutes'] as num?)?.toInt() ?? 0,
      latestWeightKg: (json['latestWeightKg'] as num?)?.toDouble() ?? 0,
      sampleHeightCm: (json['sampleHeightCm'] as num?)?.toDouble() ?? 0,
    );
  }

  final String sampleUserName;
  final int weeklyWorkoutsCompleted;
  final int weeklyWorkoutTarget;
  final double dailyCaloriesKcal;
  final double dailyCalorieTargetKcal;
  final int dailyWaterMl;
  final int dailyWaterTargetMl;
  final int lastSleepMinutes;
  final int sleepTargetMinutes;
  final double latestWeightKg;
  final double sampleHeightCm;
}

class GuestDemoData {
  const GuestDemoData({
    required this.isDemoData,
    required this.label,
    required this.disclaimer,
    required this.summary,
  });

  factory GuestDemoData.fromJson(Map<String, dynamic> json) {
    return GuestDemoData(
      isDemoData: json['isDemoData'] == true,
      label: json['label'] as String? ?? 'Sample Guest Data (Fictional)',
      disclaimer: json['disclaimer'] as String? ?? '',
      summary: GuestDemoSummary.fromJson(
        json['summary'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }

  final bool isDemoData;
  final String label;
  final String disclaimer;
  final GuestDemoSummary summary;
}
