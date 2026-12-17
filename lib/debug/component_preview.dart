import 'package:flutter/material.dart';

import '../core/constants/app_dimensions.dart';

import 'package:fitpulse/core/widgets/app_button.dart';
import 'package:fitpulse/core/widgets/app_text_field.dart';
import 'package:fitpulse/core/widgets/app_card.dart';
import 'package:fitpulse/core/widgets/loading_state_widget.dart';
import 'package:fitpulse/core/widgets/empty_state_widget.dart';
import 'package:fitpulse/core/widgets/error_state_widget.dart';
import 'package:fitpulse/core/widgets/confirmation_dialog.dart';
import 'package:fitpulse/core/widgets/guest_access_dialog.dart';
import 'package:fitpulse/core/widgets/sync_status_indicator.dart';

class ComponentPreview extends StatefulWidget {
  const ComponentPreview({super.key});
  @override
  State<ComponentPreview> createState() => _ComponentPreviewState();
}

class _ComponentPreviewState extends State<ComponentPreview> {
  final form = GlobalKey<FormState>();
  int page = 0;
  String result = 'No action';
  void report(String value) {
    if (mounted) setState(() => result = value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Dev preview')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              key: ValueKey(page),
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              children: [
                if (page == 0) ...[
                  AppButton(
                    label: 'Primary',
                    icon: Icons.check,
                    onPressed: () => report('Primary tapped'),
                  ),
                  AppButton(
                    label: 'Outlined',
                    variant: AppButtonVariant.outlined,
                    onPressed: () => report('Outlined tapped'),
                  ),
                  const AppButton(label: 'Disabled', onPressed: null),
                  AppButton(
                    label: 'Loading',
                    loading: true,
                    onPressed: () => report('Unexpected tap'),
                  ),
                  AppCard(
                    title: 'Sample form',
                    child: Form(
                      key: form,
                      child: Column(
                        children: [
                          AppTextField(
                            label: 'Example',
                            validator: (v) => v == null || v.isEmpty
                                ? 'Enter an example'
                                : null,
                          ),
                          const SizedBox(height: AppDimensions.fieldGap),
                          const AppTextField(
                            label: 'Demo only',
                            password: true,
                            initialValue: 'Preview',
                          ),
                          AppButton(
                            label: 'Validate',
                            onPressed: () => report(
                              form.currentState!.validate()
                                  ? 'Valid'
                                  : 'Check field',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ] else if (page == 1) ...[
                  AppButton(
                    label: 'Confirmation',
                    onPressed: () async {
                      final ok = await const ConfirmationDialog(
                        title: 'Discard example?',
                        message: 'This preview makes no changes.',
                        destructive: true,
                        confirmLabel: 'Discard',
                      ).show(context);
                      report(ok ? 'Confirmed' : 'Cancelled');
                    },
                  ),
                  AppButton(
                    label: 'Guest dialog',
                    variant: AppButtonVariant.outlined,
                    onPressed: () async =>
                        report((await GuestAccessDialog.show(context)).name),
                  ),
                  const SizedBox(height: AppDimensions.sectionGap),
                  const LoadingStateWidget(message: 'Loading example'),
                  AppCard(
                    child: EmptyStateWidget(
                      icon: Icons.inbox_outlined,
                      title: 'No examples',
                      actionLabel: 'Add example',
                      onAction: () => report('Add tapped'),
                    ),
                  ),
                  AppCard(
                    child: ErrorStateWidget(
                      title: 'Example unavailable',
                      message: 'Demo error',
                      onRetry: () => report('Retry tapped'),
                    ),
                  ),
                ] else ...[
                  Text(
                    'Sample statuses only',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  for (final status in SyncStatus.values)
                    AppCard(child: SyncStatusIndicator(status: status)),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppDimensions.space8),
            child: Row(
              children: [
                Expanded(child: Text(result)),
                AppButton(
                  label: 'Next',
                  onPressed: () => setState(() {
                    page = (page + 1) % 3;
                    result = 'No action';
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
