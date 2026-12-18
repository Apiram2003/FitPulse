import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../auth/viewmodels/auth_session_controller.dart';

/// M08.2 Account Security screen: email/verification status, provider info,
/// reauthenticated password change, password reset, and logout.
class AccountSecurityScreen extends StatefulWidget {
  const AccountSecurityScreen({super.key});

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen> {
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _localError;
  String? _localInfo;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitPasswordChange(AuthSessionController session) async {
    final current = _currentCtrl.text;
    final next = _newCtrl.text;
    final confirm = _confirmCtrl.text;

    if (current.isEmpty) {
      setState(() {
        _localError = 'Enter your current password.';
        _localInfo = null;
      });
      return;
    }
    if (next.length < 8 || next.length > 4096) {
      setState(() {
        _localError = 'New password must be 8 to 4096 characters.';
        _localInfo = null;
      });
      return;
    }
    if (next != confirm) {
      setState(() {
        _localError = 'New password and confirmation do not match.';
        _localInfo = null;
      });
      return;
    }

    setState(() {
      _localError = null;
      _localInfo = null;
    });
    final ok = await session.changePassword(
      currentPassword: current,
      newPassword: next,
    );
    if (!mounted) return;
    if (ok) {
      _currentCtrl.clear();
      _newCtrl.clear();
      _confirmCtrl.clear();
      setState(() {
        _localInfo = 'Password updated successfully.';
        _localError = null;
      });
    } else {
      setState(() {
        _localError =
            session.errorMessage ?? 'Unable to update password right now.';
      });
    }
  }

  Future<void> _sendReset(AuthSessionController session, String email) async {
    final ok = await session.sendPasswordReset(email: email);
    if (!mounted) return;
    setState(() {
      if (ok) {
        _localInfo =
            'If an account exists for this email address, password reset instructions will be sent.';
        _localError = null;
      } else {
        _localError = session.errorMessage;
      }
    });
  }

  Future<void> _logout(AuthSessionController session) async {
    final ok = await const ConfirmationDialog(
      title: 'Log out?',
      message: 'Sign out of your FitPulse account on this device?',
      confirmLabel: 'Log out',
    ).show(context);
    if (!ok || !mounted) return;
    await session.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<AuthSessionController?>();
    final user = session?.user;
    final email = session?.profile?.email ?? user?.email ?? 'Unavailable';

    return Scaffold(
      appBar: AppBar(title: const Text('Account Security')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account Details', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                Text('Email: $email', style: theme.textTheme.bodyMedium),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Verification: ${user?.emailVerified == true ? 'Verified' : 'Not verified'}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppDimensions.space4),
                Text(
                  'Sign-in provider: Email & Password',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          if (session != null && user != null) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Change Password', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppDimensions.space8),
                  TextField(
                    controller: _currentCtrl,
                    obscureText: _obscureCurrent,
                    decoration: InputDecoration(
                      labelText: 'Current password',
                      suffixIcon: IconButton(
                        tooltip: 'Toggle current password visibility',
                        onPressed: () =>
                            setState(() => _obscureCurrent = !_obscureCurrent),
                        icon: Icon(
                          _obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  TextField(
                    controller: _newCtrl,
                    obscureText: _obscureNew,
                    decoration: InputDecoration(
                      labelText: 'New password (8–4096 chars)',
                      suffixIcon: IconButton(
                        tooltip: 'Toggle new password visibility',
                        onPressed: () =>
                            setState(() => _obscureNew = !_obscureNew),
                        icon: Icon(
                          _obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  TextField(
                    controller: _confirmCtrl,
                    obscureText: _obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Confirm new password',
                      suffixIcon: IconButton(
                        tooltip: 'Toggle confirm password visibility',
                        onPressed: () =>
                            setState(() => _obscureConfirm = !_obscureConfirm),
                        icon: Icon(
                          _obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (_localError != null) ...[
                    const SizedBox(height: AppDimensions.space8),
                    Text(
                      _localError!,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                  if (_localInfo != null) ...[
                    const SizedBox(height: AppDimensions.space8),
                    Text(
                      _localInfo!,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppDimensions.space12),
                  AppButton(
                    label: 'Update Password',
                    loading: session.isBusy,
                    onPressed: () => _submitPasswordChange(session),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.space12),
            Wrap(
              spacing: AppDimensions.space8,
              runSpacing: AppDimensions.space8,
              children: [
                OutlinedButton.icon(
                  onPressed: session.isBusy
                      ? null
                      : () => _sendReset(session, email),
                  icon: const Icon(Icons.lock_reset_outlined),
                  label: const Text('Send Password Reset Email'),
                ),
                OutlinedButton.icon(
                  onPressed: session.isBusy ? null : () => _logout(session),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log Out'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
