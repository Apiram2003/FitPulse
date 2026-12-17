import 'package:flutter/widgets.dart';

import 'app.dart';
import 'core/services/firebase_initialisation_service.dart';
import 'features/auth/repositories/auth_repository.dart';
import 'features/auth/viewmodels/auth_session_controller.dart';
import 'features/profile/repositories/profile_repository.dart';
import 'features/settings/repositories/theme_preferences_repository.dart';
import 'features/settings/viewmodels/theme_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final theme = ThemeViewModel(ThemePreferencesRepository());
  await theme.load();
  final firebase = FirebaseInitialisationService()..start();
  final authSession = AuthSessionController(
    FirebaseAuthRepository(),
    profileRepository: FirestoreProfileRepository(),
    firebase: firebase,
  )..restoreSession();
  runApp(
    FitPulseApp(
      initializedTheme: theme,
      firebase: firebase,
      authSession: authSession,
    ),
  );
}
