import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../viewmodels/auth_session_controller.dart';
import '../widgets/auth_form.dart';

class ProfileSetupScreen extends StatelessWidget {
  const ProfileSetupScreen({super.key});

  Widget _choice(String label, List<String> options, {bool optional = false}) =>
      DropdownButtonFormField<String>(
        decoration: InputDecoration(labelText: label),
        isExpanded: true,
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (_) {},
        validator: optional ? null : FormValidators.selection,
      );

  Widget _picker<T>(
    String label,
    String Function(T) display,
    Future<T?> Function(BuildContext, T?) pick,
    FormFieldValidator<T> validate,
  ) => FormField<T>(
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
            if (field.mounted && value != null) field.didChange(value);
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

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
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
        _choice('Gender (optional)', [
          'Woman',
          'Man',
          'Non-binary',
          'Prefer not to say',
        ], optional: true),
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
        _choice('Primary fitness objective', [
          'General fitness',
          'Build strength',
          'Improve endurance',
          'Manage weight',
          'Other',
        ]),
        _choice('Fitness experience level', [
          'Beginner',
          'Intermediate',
          'Advanced',
        ]),
        _choice('Activity level', ['Low', 'Moderate', 'High']),
        _choice('Preferred workout location', [
          'Home',
          'Gym',
          'Outdoors',
          'No preference',
        ]),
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
                  for (final day in [
                    'Mon',
                    'Tue',
                    'Wed',
                    'Thu',
                    'Fri',
                    'Sat',
                    'Sun',
                  ])
                    FilterChip(
                      label: Text(day),
                      selected: field.value!.contains(day),
                      onSelected: (selected) {
                        final days = {...field.value!};
                        if (selected) {
                          days.add(day);
                        } else {
                          days.remove(day);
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
      links: [
        if (context.watch<AuthSessionController?>() != null)
          AppButton(
            label: 'Sign Out',
            variant: AppButtonVariant.text,
            onPressed: () async {
              await context.read<AuthSessionController>().signOut();
              if (!context.mounted) return;
              Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.welcome,
                (_) => false,
              );
            },
          ),
      ],
    );
  }
}
