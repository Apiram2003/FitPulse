import 'package:flutter/widgets.dart';

import 'app.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final theme = ThemeViewModel(ThemePreferencesRepository());
  await theme.load();
  runApp(FitPulseApp(initializedTheme: theme));
}
