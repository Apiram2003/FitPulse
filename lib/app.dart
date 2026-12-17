import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes/app_router.dart';
import 'core/services/firebase_initialisation_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/viewmodels/auth_session_controller.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';

class FitPulseApp extends StatefulWidget {
  const FitPulseApp({
    super.key,
    this.initializedTheme,
    this.firebase,
    this.authSession,
  });
  final FirebaseInitialisationService? firebase;
  final ThemeViewModel? initializedTheme;
  final AuthSessionController? authSession;

  @override
  State<FitPulseApp> createState() => _FitPulseAppState();
}

class _FitPulseAppState extends State<FitPulseApp> {
  late final router = AppRouter(session: widget.authSession);
  @override
  Widget build(BuildContext context) {
    final app = ChangeNotifierProvider(
      create: (_) =>
          widget.initializedTheme ??
          ThemeViewModel(ThemePreferencesRepository()),
      child: Consumer<ThemeViewModel>(
        builder: (_, vm, child) => MaterialApp(
          builder: widget.firebase == null ? null : _startupStatus,
          title: 'FitPulse',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: vm.mode,
          themeAnimationDuration: Duration.zero,
          onGenerateRoute: router.generate,
          onGenerateInitialRoutes: (_) => [
            router.generate(
              const RouteSettings(name: Navigator.defaultRouteName),
            ),
          ],
        ),
      ),
    );
    Widget root = app;
    final firebase = widget.firebase;
    if (firebase != null) {
      root = ChangeNotifierProvider.value(value: firebase, child: root);
    }
    final session = widget.authSession;
    if (session != null) {
      root = ChangeNotifierProvider.value(value: session, child: root);
    }
    return root;
  }

  Widget _startupStatus(BuildContext context, Widget? navigator) {
    final firebase = context.watch<FirebaseInitialisationService>();
    return Column(
      children: [
        if (firebase.status == FirebaseStatus.failed)
          Material(
            color: Theme.of(context).colorScheme.errorContainer,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Cloud services unavailable. Guest Mode still works.',
                      ),
                    ),
                    TextButton(
                      onPressed: firebase.start,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(key: const ValueKey('navigation'), child: navigator!),
      ],
    );
  }
}
