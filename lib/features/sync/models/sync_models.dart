import '../../../core/widgets/sync_status_indicator.dart';

enum SyncModuleId {
  workout('Workout'),
  nutrition('Nutrition'),
  weight('Weight and BMI'),
  water('Water Intake'),
  sleep('Sleep Tracking'),
  goals('Fitness Goals'),
  profile('Profile'),
  settings('Application Settings');

  const SyncModuleId(this.label);
  final String label;
}

class ModuleSyncState {
  const ModuleSyncState({
    required this.id,
    required this.status,
    required this.initialized,
    required this.hasPendingWrites,
    required this.isFromCache,
    this.errorMessage,
    this.detail,
  });

  final SyncModuleId id;
  final SyncStatus status;
  final bool initialized;
  final bool hasPendingWrites;
  final bool isFromCache;
  final String? errorMessage;
  final String? detail;
}
