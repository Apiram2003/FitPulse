import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../auth/viewmodels/auth_session_controller.dart';
import '../../health/models/bmi_calculator.dart';
import '../../health/viewmodels/weight_viewmodel.dart';
import '../../settings/viewmodels/settings_viewmodel.dart';
import '../models/user_profile.dart';

/// My Profile overview & Edit Profile screen (M08.2).
class MyProfileScreen extends StatelessWidget {
  const MyProfileScreen({super.key});

  static int? calculateAge(String? dobIso, {DateTime? now}) {
    final dob = FitPulseDateTime.tryParseLocalDate(dobIso);
    if (dob == null) return null;
    final ref = now ?? DateTime.now();
    var age = ref.year - dob.year;
    if (ref.month < dob.month ||
        (ref.month == dob.month && ref.day < dob.day)) {
      age--;
    }
    return age;
  }

  static String initials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'FP';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _openEditor(
    BuildContext context,
    AuthSessionController session,
    UserProfile profile,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditProfileDialog(session: session, profile: profile),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.watch<AuthSessionController?>();
    final weightVm = context.watch<WeightViewModel?>();
    final settingsVm = context.watch<SettingsViewModel?>();
    final profile = session?.profile;
    final user = session?.user;

    if (session != null && session.isBusy && profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: const LoadingStateWidget(message: 'Loading profile'),
      );
    }

    if (profile == null || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: session?.errorMessage != null
                ? ErrorStateWidget(
                    title: 'Unable to load profile',
                    message: session!.errorMessage!,
                    onRetry: session.restoreSession,
                  )
                : const EmptyStateWidget(
                    icon: Icons.person_outline,
                    title: 'Profile unavailable',
                    description: 'Sign in with a verified account to view your profile.',
                  ),
          ),
        ),
      );
    }

    final age = calculateAge(profile.dateOfBirth);
    final latestWeight = weightVm?.latestRecord;
    final bmiResult = (latestWeight != null && profile.heightCm != null)
        ? BmiCalculator.calculate(
            weightKg: latestWeight.weightKg,
            heightCm: profile.heightCm,
          )
        : null;
    final dobDisplay = profile.dateOfBirth != null
        ? (settingsVm?.formatIsoDate(profile.dateOfBirth!) ??
              profile.dateOfBirth!)
        : 'Not set';

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: ListView(
        padding: const EdgeInsets.all(AppDimensions.screenPadding),
        children: [
          AppCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    initials(profile.fullName),
                    style: theme.textTheme.titleLarge!.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.space16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.fullName, style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppDimensions.space4),
                      Text(profile.email, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppDimensions.space4),
                      Row(
                        children: [
                          Icon(
                            user.emailVerified
                                ? Icons.verified_outlined
                                : Icons.mark_email_unread_outlined,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: AppDimensions.space4),
                          Text(
                            user.emailVerified
                                ? 'Email verified'
                                : 'Verification pending',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          Wrap(
            spacing: AppDimensions.space8,
            runSpacing: AppDimensions.space8,
            children: [
              AppButton(
                label: 'Edit Profile',
                icon: Icons.edit_outlined,
                onPressed: () => _openEditor(context, session!, profile),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushNamed(AppRoutes.accountSecurity),
                icon: const Icon(Icons.security_outlined),
                label: const Text('Account Security'),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Personal Details', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                _DetailRow(
                  label: 'Date of Birth',
                  value: age != null ? '$dobDisplay (Age $age)' : dobDisplay,
                ),
                _DetailRow(
                  label: 'Gender',
                  value: profile.gender != null
                      ? (ProfileContracts.genderOptions[profile.gender] ??
                            profile.gender!)
                      : 'Not specified',
                ),
                _DetailRow(
                  label: 'Height',
                  value: profile.heightCm != null
                      ? '${profile.heightCm!.toStringAsFixed(1)} cm'
                      : 'Not set',
                ),
                _DetailRow(
                  label: 'Latest Weight',
                  value: latestWeight != null
                      ? '${latestWeight.weightKg.toStringAsFixed(1)} kg'
                      : 'No weight recorded',
                ),
                _DetailRow(
                  label: 'Calculated BMI',
                  value: bmiResult != null
                      ? '${bmiResult.bmi.toStringAsFixed(1)} (${bmiResult.classification.label})'
                      : 'Unavailable',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fitness Preferences', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppDimensions.space8),
                _DetailRow(
                  label: 'Fitness Objective',
                  value:
                      ProfileContracts.objectiveOptions[profile
                          .fitnessObjective] ??
                      'Not set',
                ),
                _DetailRow(
                  label: 'Experience Level',
                  value:
                      ProfileContracts.experienceOptions[profile
                          .experienceLevel] ??
                      'Not set',
                ),
                _DetailRow(
                  label: 'Activity Level',
                  value:
                      ProfileContracts.activityOptions[profile.activityLevel] ??
                      'Not set',
                ),
                _DetailRow(
                  label: 'Workout Location',
                  value:
                      ProfileContracts.locationOptions[profile
                          .workoutLocation] ??
                      'Not set',
                ),
                _DetailRow(
                  label: 'Preferred Days',
                  value: profile.preferredWorkoutDays.isEmpty
                      ? 'None selected'
                      : profile.preferredWorkoutDays
                            .map(
                              (d) =>
                                  ProfileContracts.weekdayOptions[d] ?? d,
                            )
                            .join(', '),
                ),
                _DetailRow(
                  label: 'Preferred Time',
                  value: profile.preferredWorkoutTime ?? 'Not set',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppDimensions.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
          const SizedBox(width: AppDimensions.space8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.session, required this.profile});

  final AuthSessionController session;
  final UserProfile profile;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _timeCtrl;
  late String _dob;
  String? _gender;
  late String _objective;
  late String _experience;
  late String _activity;
  late String _location;
  late List<String> _days;
  String? _error;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl = TextEditingController(text: p.fullName);
    _heightCtrl = TextEditingController(
      text: p.heightCm?.toStringAsFixed(1) ?? '',
    );
    _timeCtrl = TextEditingController(text: p.preferredWorkoutTime ?? '');
    _dob = p.dateOfBirth ?? '2000-01-01';
    _gender = p.gender;
    _objective = p.fitnessObjective ?? 'general_fitness';
    _experience = p.experienceLevel ?? 'beginner';
    _activity = p.activityLevel ?? 'moderate';
    _location = p.workoutLocation ?? 'home';
    _days = [...p.preferredWorkoutDays];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _heightCtrl.dispose();
    _timeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final initial =
        FitPulseDateTime.tryParseLocalDate(_dob) ?? DateTime(2000, 1, 1);
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920, 1, 1),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dob = FitPulseDateTime.formatLocalDate(picked);
      _error = null;
    });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || name.length > 100) {
      setState(() => _error = 'Enter your full name (1–100 characters).');
      return;
    }
    final age = MyProfileScreen.calculateAge(_dob);
    if (age == null || age < 18) {
      setState(() => _error = 'You must be at least 18 years old.');
      return;
    }
    final height = double.tryParse(_heightCtrl.text.trim());
    if (height == null || !height.isFinite || height < 50 || height > 300) {
      setState(() => _error = 'Height must be between 50 and 300 cm.');
      return;
    }
    final rawTime = _timeCtrl.text.trim();
    if (rawTime.isNotEmpty && !FitPulseDateTime.isValidLocalTime(rawTime)) {
      setState(() => _error = 'Preferred workout time must be HH:mm (24h).');
      return;
    }

    final updated = UserProfile(
      uid: widget.profile.uid,
      fullName: name,
      email: widget.profile.email,
      dateOfBirth: _dob,
      gender: _gender,
      heightCm: height,
      fitnessObjective: _objective,
      experienceLevel: _experience,
      activityLevel: _activity,
      workoutLocation: _location,
      preferredWorkoutDays: _days,
      preferredWorkoutTime: rawTime.isEmpty ? null : rawTime,
      profileCompleted: widget.profile.profileCompleted,
      termsVersion: widget.profile.termsVersion,
    );

    final ok = await widget.session.updateProfileDetails(updated);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(
        () => _error =
            widget.session.errorMessage ?? 'Unable to update profile.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Full name'),
            ),
            const SizedBox(height: AppDimensions.space12),
            OutlinedButton.icon(
              onPressed: _pickDob,
              icon: const Icon(Icons.cake_outlined),
              label: Text('Date of birth: $_dob'),
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String?>(
              initialValue: _gender,
              decoration: const InputDecoration(labelText: 'Gender (optional)'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Prefer not to specify'),
                ),
                for (final e in ProfileContracts.genderOptions.entries)
                  DropdownMenuItem<String?>(
                    value: e.key,
                    child: Text(e.value),
                  ),
              ],
              onChanged: (v) => setState(() => _gender = v),
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _heightCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Height (cm)'),
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _objective,
              decoration: const InputDecoration(labelText: 'Fitness objective'),
              items: [
                for (final e in ProfileContracts.objectiveOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _objective = v);
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _experience,
              decoration: const InputDecoration(labelText: 'Experience level'),
              items: [
                for (final e in ProfileContracts.experienceOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _experience = v);
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _activity,
              decoration: const InputDecoration(labelText: 'Activity level'),
              items: [
                for (final e in ProfileContracts.activityOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _activity = v);
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            DropdownButtonFormField<String>(
              initialValue: _location,
              decoration: const InputDecoration(labelText: 'Workout location'),
              items: [
                for (final e in ProfileContracts.locationOptions.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _location = v);
              },
            ),
            const SizedBox(height: AppDimensions.space12),
            Text('Preferred workout days', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppDimensions.space4),
            Wrap(
              spacing: AppDimensions.space4,
              runSpacing: AppDimensions.space4,
              children: [
                for (final e in ProfileContracts.weekdayOptions.entries)
                  FilterChip(
                    label: Text(e.value),
                    selected: _days.contains(e.key),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        if (!_days.contains(e.key)) _days.add(e.key);
                      } else {
                        _days.remove(e.key);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.space12),
            TextField(
              controller: _timeCtrl,
              decoration: const InputDecoration(
                labelText: 'Preferred workout time (HH:mm, optional)',
                hintText: '18:00',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppDimensions.space8),
              Text(
                _error!,
                style: theme.textTheme.bodySmall!.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: widget.session.isBusy ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
