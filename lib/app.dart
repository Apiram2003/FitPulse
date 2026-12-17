import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';

class FitPulseApp extends StatefulWidget {
  const FitPulseApp({super.key, this.initializedTheme});
  final ThemeViewModel? initializedTheme;

  @override
  State<FitPulseApp> createState() => _FitPulseAppState();
}

class _FitPulseAppState extends State<FitPulseApp> {
  final router = AppRouter();
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) =>
          widget.initializedTheme ??
          ThemeViewModel(ThemePreferencesRepository()),
      child: Consumer<ThemeViewModel>(
        builder: (_, vm, child) => MaterialApp(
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
  }
}
