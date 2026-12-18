import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/confirmation_dialog.dart';
import '../viewmodels/sync_viewmodel.dart';

/// Protects unsynchronised local changes when an authenticated user attempts
/// to log out. Returns `true` only if it is safe or explicitly confirmed to
/// proceed with logout.
abstract final class LogoutProtectionHelper {
  static Future<bool> confirmLogout(BuildContext context) async {
    final syncVm = context.read<SyncViewModel?>();
    if (syncVm == null || !syncVm.hasAnyPendingWrites) {
      return const ConfirmationDialog(
        title: 'Sign out?',
        message: 'You will need to sign in again to access your account.',
        confirmLabel: 'Logout',
      ).show(context);
    }

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Unsynchronised Changes'),
        content: const Text(
          'Some local fitness records have not yet been acknowledged by the server. '
          'Signing out clears this device\'s offline cache and will discard pending changes.\n\n'
          'Stay signed in to allow automatic synchronisation, or retry sync now.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'stay'),
            child: const Text('Stay Signed In'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'retry'),
            child: const Text('Retry Sync'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: Text(
              'Discard & Log Out',
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );

    if (!context.mounted) return false;
    if (choice == 'retry') {
      await syncVm.syncNow();
      return false;
    }
    if (choice == 'discard') {
      return const ConfirmationDialog(
        title: 'Discard pending changes?',
        message:
            'Unsynchronised local edits will be lost when the device cache is cleared.',
        confirmLabel: 'Discard & Log Out',
      ).show(context);
    }
    return false;
  }
}
