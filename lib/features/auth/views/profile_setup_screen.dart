import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../profile/models/user_profile.dart';
import '../viewmodels/auth_session_controller.dart';
import '../widgets/auth_form.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  bool _prefilled = false;

  DateTime? _dateOfBirth;
  String? _gender;
  String? _objective;
  String? _experience;
  String? _activity;
  String? _location;
  final Set<String> _days = <String>{};
  TimeOfDay? _preferredTime;
  bool _acceptedTerms = false;

  @override
  void dispose() {
    _fullName.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  Widget _choice(
    String label,
    Map<String, String> options, {
    bool optional = false,
    String? value,
    ValueChanged<String?>? onChanged,
  }) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    isExpanded: true,
    items: [
      for (final entry in options.entries)
        DropdownMenuItem(value: entry.key, child: Text(entry.value)),
    ],
    onChanged: onChanged ?? (_) {},
    validator: optional ? null : FormValidators.selection,
  );

  Widget _picker<T>(
    String label,
    String Function(T) display,
    Future<T?> Function(BuildContext, T?) pick,
    FormFieldValidator<T>? validate, {
    ValueChanged<T>? onPicked,
  }) => FormField<T>(
    validator: validate,
    builder: (field) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          label: field.value == null
              ? label
              : '$label · ${display(field.value as T)}',
          variant: AppButtonVariant.outlined,
          onPressed: () async {
            final value = await pick(field.context, field.value);
            if (field.mounted && value != null) {
              field.didChange(value);
              onPicked?.call(value);
            }
          },
        ),
        if (field.hasError)
          Text(
            field.errorText!,
            style: TextStyle(color: Theme.of(field.context).colorScheme.error),
          ),
      ],
    ),
  );

  Future<void> _submitLive(AuthSessionController session) async {
    FocusScope.of(context).unfocus();
    if (session.isBusy) return;
    final form = _formKey.currentState;
    if (form == null) return;
    final errors = form.validateGranularly();
    if (errors.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = errors.first.context;
        if (target.mounted) Scrollable.ensureVisible(target, alignment: 0.4);
      });
      return;
    }

    final ok = await session.completeProfile(
      fullName: _fullName.text,
      dateOfBirth: _dateOfBirth!,
      gender: _gender,
      heightCm: double.parse(_height.text.trim()),
      weightKg: double.parse(_weight.text.trim()),
      fitnessObjective: _objective!,
      experienceLevel: _experience!,
      activityLevel: _activity!,
      workoutLocation: _location!,
      preferredWorkoutDays: _days.toList(),
      preferredWorkoutTime: _preferredTime,
      explicitTermsAccepted: _acceptedTerms,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pushNamedAndRemoveUntil(context, AppRoutes.main, (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final session = context.watch<AuthSessionController?>();

    if (session == null) {
      return AuthForm(
        title: 'Profile setup',
        description: 'Step 2 of 2 · Personal preferences. Nothing is saved yet.',
        action: 'Complete setup',
        fields: [
          _picker<DateTime>(
            'Date of birth',
            (date) =>
                '${local.formatMediumDate(date)} ${date.year} · Age ${FormValidators.age(date, DateTime.now())}',
            (context, current) {
              final now = DateTime.now();
              return showDatePicker(
                context: context,
                initialDate:
                    current ?? DateTime(now.year - 18, now.month, now.day),
                firstDate: DateTime(1),
                lastDate: now,
                initialDatePickerMode: DatePickerMode.year,
              );
            },
            (date) => FormValidators.birthDate(date, DateTime.now()),
          ),
          _choice('Gender (optional)', ProfileContracts.genderOptions, optional: true),
          for (final (label, unit) in [
            ('Height', 'cm'),
            ('Current weight', 'kg'),
          ])
            AppTextField(
              label: label,
              unit: unit,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textInputAction: label == 'Height'
                  ? TextInputAction.next
                  : TextInputAction.done,
              validator: FormValidators.positive,
            ),
          _choice('Primary fitness objective', ProfileContracts.objectiveOptions),
          _choice('Fitness experience level', ProfileContracts.experienceOptions),
          _choice('Activity level', ProfileContracts.activityOptions),
          _choice('Preferred workout location', ProfileContracts.locationOptions),
          FormField<Set<String>>(
            initialValue: const {},
            validator: FormValidators.selection,
            builder: (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Preferred workout days'),
                Wrap(
                  spacing: AppDimensions.space8,
                  children: [
                    for (final entry in ProfileContracts.weekdayOptions.entries)
                      FilterChip(
                        label: Text(entry.value),
                        selected: field.value!.contains(entry.key),
                        onSelected: (selected) {
                          final days = {...field.value!};
                          if (selected) {
                            days.add(entry.key);
                          } else {
                            days.remove(entry.key);
                          }
                          field.didChange(days);
                        },
                      ),
                  ],
                ),
                if (field.hasError)
                  Text(
                    'Choose at least one workout day.',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
          _picker<TimeOfDay>(
            'Preferred workout time',
            (time) => time.format(context),
            (context, current) => showTimePicker(
              context: context,
              initialTime: current ?? TimeOfDay.now(),
            ),
            FormValidators.selection,
          ),
        ],
      );
    }

    if (!_prefilled) {
      _prefilled = true;
      _fullName.text =
          session.profile?.fullName ?? session.user?.displayName ?? '';
    }

    final theme = Theme.of(context);
    final needsConsent = !session.termsAcceptedInSession;

    return Scaffold(
      appBar: AppBar(title: const Text('FitPulse'), leading: const BackButton()),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text('Profile setup', style: theme.textTheme.displaySmall),
                ),
                const SizedBox(height: AppDimensions.space8),
                Text(
                  'Step 2 of 2 · Complete your profile to start personal tracking.',
                  style: theme.textTheme.bodyLarge!.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppDimensions.sectionGap),
                AppTextField(
                  label: 'Full name',
                  controller: _fullName,
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.requiredText,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                AppTextField(
                  label: 'Verified email',
                  initialValue: session.user?.email ?? '',
                  readOnly: true,
                  enabled: false,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _picker<DateTime>(
                  'Date of birth',
                  (date) =>
                      '${local.formatMediumDate(date)} ${date.year} · Age ${FormValidators.age(date, DateTime.now())}',
                  (context, current) {
                    final now = DateTime.now();
                    return showDatePicker(
                      context: context,
                      initialDate:
                          current ?? DateTime(now.year - 18, now.month, now.day),
                      firstDate: DateTime(1900),
                      lastDate: now,
                      initialDatePickerMode: DatePickerMode.year,
                    );
                  },
                  (date) => FormValidators.birthDate(date, DateTime.now()),
                  onPicked: (d) => _dateOfBirth = d,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _choice(
                  'Gender (optional)',
                  ProfileContracts.genderOptions,
                  optional: true,
                  value: _gender,
                  onChanged: (v) => _gender = v,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                AppTextField(
                  label: 'Height',
                  unit: 'cm',
                  controller: _height,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.next,
                  validator: FormValidators.positive,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                AppTextField(
                  label: 'Current weight',
                  unit: 'kg',
                  controller: _weight,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  validator: FormValidators.positive,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _choice(
                  'Primary fitness objective',
                  ProfileContracts.objectiveOptions,
                  value: _objective,
                  onChanged: (v) => _objective = v,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _choice(
                  'Fitness experience level',
                  ProfileContracts.experienceOptions,
                  value: _experience,
                  onChanged: (v) => _experience = v,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _choice(
                  'Activity level',
                  ProfileContracts.activityOptions,
                  value: _activity,
                  onChanged: (v) => _activity = v,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _choice(
                  'Preferred workout location',
                  ProfileContracts.locationOptions,
                  value: _location,
                  onChanged: (v) => _location = v,
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Preferred workout days (optional)'),
                    Wrap(
                      spacing: AppDimensions.space8,
                      children: [
                        for (final entry in ProfileContracts.weekdayOptions.entries)
                          FilterChip(
                            label: Text(entry.value),
                            selected: _days.contains(entry.key),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _days.add(entry.key);
                                } else {
                                  _days.remove(entry.key);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.fieldGap),
                _picker<TimeOfDay>(
                  'Preferred workout time (optional)',
                  (time) => time.format(context),
                  (context, current) => showTimePicker(
                    context: context,
                    initialTime: current ?? TimeOfDay.now(),
                  ),
                  null,
                  onPicked: (t) => _preferredTime = t,
                ),
                if (needsConsent) ...[
                  const SizedBox(height: AppDimensions.fieldGap),
                  FormField<bool>(
                    initialValue: false,
                    validator: FormValidators.terms,
                    builder: (field) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: field.value,
                          onChanged: (value) {
                            _acceptedTerms = value ?? false;
                            field.didChange(value);
                          },
                          title: const Text('I accept the Terms and Privacy Policy'),
                          subtitle: const Text(
                            'Accept Terms of Service and acknowledge Privacy Policy (v1.0).',
                          ),
                        ),
                        Wrap(
                          spacing: AppDimensions.space8,
                          children: [
                            AppButton(
                              label: 'Terms of Service',
                              variant: AppButtonVariant.text,
                              onPressed: () => Navigator.pushNamed(
                                context,
                                AppRoutes.termsOfService,
                              ),
                            ),
                            AppButton(
                              label: 'Privacy Policy',
                              variant: AppButtonVariant.text,
                              onPressed: () => Navigator.pushNamed(
                                context,
                                AppRoutes.privacyPolicy,
                              ),
                            ),
                          ],
                        ),
                        if (field.hasError)
                          Text(
                            field.errorText!,
                            style: theme.textTheme.bodySmall!.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.fieldGap),
                if (session.isBusy) ...[
                  const LoadingStateWidget(message: 'Saving profile'),
                  const SizedBox(height: AppDimensions.space12),
                ] else if (session.errorMessage != null) ...[
                  ErrorStateWidget(title: session.errorMessage!),
                  const SizedBox(height: AppDimensions.space12),
                ],
                AppButton(
                  label: 'Complete setup',
                  loading: session.isBusy,
                  onPressed: session.isBusy ? null : () => _submitLive(session),
                ),
                AppButton(
                  label: 'Sign Out',
                  variant: AppButtonVariant.text,
                  onPressed: session.isBusy
                      ? null
                      : () async {
                          await session.signOut();
                          if (!context.mounted) return;
                          Navigator.pushNamedAndRemoveUntil(
                            context,
                            AppRoutes.welcome,
                            (_) => false,
                          );
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
