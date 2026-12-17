import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';

enum SyncStatus {
  online('Online', Icons.wifi),
  offline('Offline', Icons.wifi_off),
  syncing('Syncing', Icons.sync),
  pending('Pending changes', Icons.schedule),
  synchronised('Synchronised', Icons.cloud_done_outlined),
  error('Sync error', Icons.sync_problem),
  unknown('Status unavailable', Icons.help_outline);

  const SyncStatus(this.label, this.icon);
  final String label;
  final IconData icon;
}

class SyncStatusIndicator extends StatelessWidget {
  const SyncStatusIndicator({
    super.key,
    required this.status,
    this.pendingCount,
  }) : assert(
         pendingCount == null ||
             (pendingCount >= 0 && status == SyncStatus.pending),
       );
  final SyncStatus status;
  final int? pendingCount;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = pendingCount == null
        ? status.label
        : '${status.label} ($pendingCount)';
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppDimensions.iconGap,
        children: [
          Icon(
            status.icon,
            color: status == SyncStatus.error
                ? scheme.error
                : scheme.onSurfaceVariant,
          ),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
