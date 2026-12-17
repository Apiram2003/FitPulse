import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_dimensions.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/loading_state_widget.dart';
import '../../../core/widgets/error_state_widget.dart';
import '../viewmodels/auth_form_viewmodel.dart';

class AuthForm extends StatelessWidget {
  const AuthForm({
    super.key,
    required this.title,
    required this.description,
    required this.action,
    required this.fields,
    this.links = const [],
    this.verification = false,
  });
  final String title, description, action;
  final List<Widget> fields, links;
  final bool verification;

  static void submit(BuildContext context) {
    FocusScope.of(context).unfocus();
    final model = context.read<AuthFormViewModel>();
    if (model.feedback == AuthFeedback.loading) return;
    final errors = Form.of(context).validateGranularly();
    model.present(
      errors.isEmpty ? AuthFeedback.unavailable : AuthFeedback.idle,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      final target = errors.isEmpty ? context : errors.first.context;
      if (target.mounted) Scrollable.ensureVisible(target, alignment: 0.4);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChangeNotifierProvider(
      create: (_) => AuthFormViewModel(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('FitPulse'),
          leading: const BackButton(),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: Form(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: theme.textTheme.displaySmall),
                  ),
                  const SizedBox(height: AppDimensions.space8),
                  Text(
                    description,
                    style: theme.textTheme.bodyLarge!.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.sectionGap),
                  for (final field in fields) ...[
                    field,
                    const SizedBox(height: AppDimensions.fieldGap),
                  ],
                  Consumer<AuthFormViewModel>(
                    builder: (context, vm, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (vm.feedback != AuthFeedback.idle) ...[
                          switch (vm.feedback) {
                            AuthFeedback.loading => const LoadingStateWidget(
                              message: 'Please wait',
                            ),
                            AuthFeedback.error => const ErrorStateWidget(
                              title: 'Unable to complete this request.',
                            ),
                            AuthFeedback.verified when verification =>
                              Semantics(
                                liveRegion: true,
                                child: Text('Email verified.'),
                              ),
                            _ => Semantics(
                              liveRegion: true,
                              child: Text(
                                'Authentication is not connected yet. No changes were made or emails sent.',
                              ),
                            ),
                          },
                          const SizedBox(height: AppDimensions.space12),
                        ],
                        AppButton(
                          label: action,
                          loading: vm.feedback == AuthFeedback.loading,
                          onPressed: () => submit(context),
                        ),
                      ],
                    ),
                  ),
                  ...links,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
