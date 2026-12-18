import 'package:flutter/material.dart';

import '../../features/auth/viewmodels/auth_session_controller.dart';
import '../../features/auth/views/welcome_screen.dart';
import '../../features/auth/views/login_screen.dart';
import '../../features/auth/views/register_screen.dart';
import '../../features/auth/views/forgot_password_screen.dart';
import '../../features/auth/views/profile_setup_screen.dart';
import '../../features/auth/views/email_verification_screen.dart';
import '../../features/analytics/views/analytics_screen.dart';
import '../../features/dashboard/views/main_navigation_screen.dart';
import '../../features/goals/views/fitness_goals_screen.dart';
import '../../features/goals/views/goal_history_screen.dart';
import '../../features/health/views/bmi_calculator_screen.dart';
import '../../features/health/views/sleep_dashboard_screen.dart';
import '../../features/health/views/sleep_history_screen.dart';
import '../../features/health/views/water_dashboard_screen.dart';
import '../../features/health/views/water_history_screen.dart';
import '../../features/health/views/weight_history_screen.dart';
import '../../features/legal/data/legal_documents.dart';
import '../../features/legal/views/legal_document_screen.dart';
import '../../features/nutrition/views/favourite_foods_screen.dart';
import '../../features/nutrition/views/food_library_screen.dart';
import '../../features/nutrition/views/meal_planner_screen.dart';
import '../../features/nutrition/views/nutrition_history_screen.dart';
import '../../features/notifications/views/notification_settings_screen.dart';
import '../../features/profile/views/account_security_screen.dart';
import '../../features/profile/views/my_profile_screen.dart';
import '../../features/reports/views/progress_reports_screen.dart';
import '../../features/settings/views/about_screen.dart';
import '../../features/settings/views/appearance_screen.dart';
import '../../features/settings/views/application_settings_screen.dart';
import '../../features/settings/views/help_centre_screen.dart';
import '../../features/sync/views/sync_centre_screen.dart';
import '../../features/workout/views/exercise_library_screen.dart';
import '../../features/workout/views/workout_history_screen.dart';
import '../../features/workout/views/workout_templates_screen.dart';
import '../constants/app_dimensions.dart';
import '../widgets/empty_state_widget.dart';
import 'app_routes.dart';
import 'route_guard.dart';

class AppRouter {
  AppRouter({this.session});

  final AuthSessionController? session;
  AccessState _state = AccessState.visitor;

  AccessState get _currentAccess => session?.accessState ?? _state;

  void _changeGuest(BuildContext context, bool enter) {
    final next = enter ? AccessState.guest : AccessState.visitor;
    if (_currentAccess == next || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (session != null) {
      if (enter) {
        session!.enterGuest();
      } else {
        session!.exitGuest();
      }
    } else {
      _state = next;
    }
    Navigator.of(context).pushNamedAndRemoveUntil(
      enter ? AppRoutes.main : AppRoutes.welcome,
      (_) => false,
    );
  }

  Route<void> generate(RouteSettings settings) {
    final name = settings.name;
    final known =
        name == AppRoutes.welcome ||
        name == AppRoutes.main ||
        name == AppRoutes.exerciseLibrary ||
        name == AppRoutes.workoutTemplates ||
        name == AppRoutes.workoutHistory ||
        name == AppRoutes.foodLibrary ||
        name == AppRoutes.mealPlanner ||
        name == AppRoutes.favouriteFoods ||
        name == AppRoutes.nutritionHistory ||
        name == AppRoutes.bmiCalculator ||
        name == AppRoutes.weightHistory ||
        name == AppRoutes.waterDashboard ||
        name == AppRoutes.waterHistory ||
        name == AppRoutes.sleepDashboard ||
        name == AppRoutes.sleepHistory ||
        name == AppRoutes.goals ||
        name == AppRoutes.goalHistory ||
        name == AppRoutes.analytics ||
        name == AppRoutes.settings ||
        name == AppRoutes.profile ||
        name == AppRoutes.accountSecurity ||
        name == AppRoutes.reports ||
        name == AppRoutes.reminders ||
        name == AppRoutes.sync ||
        name == AppRoutes.help ||
        name == AppRoutes.about ||
        name == AppRoutes.appearance ||
        AppRoutes.legal.contains(name) ||
        AppRoutes.auth.contains(name) ||
        AppRoutes.unavailable.containsKey(name);
    final access = _currentAccess;
    final allowed = RouteGuard.allows(name, access);
    Widget build(BuildContext context) {
      if (!known || settings.arguments != null) {
        return const _Notice('Page unavailable', 'This link is invalid.');
      }
      if (!allowed) {
        return const _Notice(
          'Access restricted',
          'This destination is unavailable with your current access.',
        );
      }
      switch (name) {
        case AppRoutes.login:
          return LoginScreen(
            onGuest: () {
              if (access == AccessState.guest) {
                Navigator.pop(context);
              } else {
                _changeGuest(context, true);
              }
            },
          );
        case AppRoutes.registration:
          return const RegisterScreen();
        case AppRoutes.forgotPassword:
          return const ForgotPasswordScreen();
        case AppRoutes.verifyEmail:
          return EmailVerificationScreen(registeredEmail: session?.user?.email);
        case AppRoutes.profileSetup:
          return const ProfileSetupScreen();
        case AppRoutes.welcome:
          return WelcomeScreen(onGuest: () => _changeGuest(context, true));
        case AppRoutes.main:
          return MainNavigationScreen(
            access: access,
            onExit: () async {
              if (session != null && access != AccessState.guest) {
                await session!.signOut();
                if (!context.mounted) return;
                Navigator.of(context)
                    .pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
              } else {
                _changeGuest(context, false);
              }
            },
          );
        case AppRoutes.appearance:
          return const AppearanceScreen();
        case AppRoutes.exerciseLibrary:
          return const ExerciseLibraryScreen();
        case AppRoutes.workoutTemplates:
          return const WorkoutTemplatesScreen();
        case AppRoutes.workoutHistory:
          return const WorkoutHistoryScreen();
        case AppRoutes.foodLibrary:
          return const FoodLibraryScreen();
        case AppRoutes.mealPlanner:
          return const MealPlannerScreen();
        case AppRoutes.favouriteFoods:
          return const FavouriteFoodsScreen();
        case AppRoutes.nutritionHistory:
          return const NutritionHistoryScreen();
        case AppRoutes.bmiCalculator:
          return const BmiCalculatorScreen();
        case AppRoutes.weightHistory:
          return const WeightHistoryScreen();
        case AppRoutes.waterDashboard:
          return const WaterDashboardScreen();
        case AppRoutes.waterHistory:
          return const WaterHistoryScreen();
        case AppRoutes.sleepDashboard:
          return const SleepDashboardScreen();
        case AppRoutes.sleepHistory:
          return const SleepHistoryScreen();
        case AppRoutes.goals:
          return const FitnessGoalsScreen();
        case AppRoutes.goalHistory:
          return const GoalHistoryScreen();
        case AppRoutes.analytics:
          return AnalyticsScreen(isGuestOverride: access == AccessState.guest);
        case AppRoutes.settings:
          return const ApplicationSettingsScreen();
        case AppRoutes.profile:
          return const MyProfileScreen();
        case AppRoutes.accountSecurity:
          return const AccountSecurityScreen();
        case AppRoutes.reports:
          return const ProgressReportsScreen();
        case AppRoutes.reminders:
          return const NotificationSettingsScreen();
        case AppRoutes.sync:
          return const SyncCentreScreen();
        case AppRoutes.help:
          return const HelpCentreScreen();
        case AppRoutes.about:
          return const AboutScreen();
        case AppRoutes.termsOfService:
          return const LegalDocumentScreen(
            document: LegalDocuments.termsOfService,
          );
        case AppRoutes.privacyPolicy:
          return const LegalDocumentScreen(
            document: LegalDocuments.privacyPolicy,
          );
        default:
          return _Notice(
            AppRoutes.unavailable[name]!,
            'This feature is still in development.',
          );
      }
    }

    return MaterialPageRoute<void>(settings: settings, builder: build);
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.title, this.message);
  final String title, message;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.screenPadding),
          child: EmptyStateWidget(
            icon: Icons.info_outline,
            title: title,
            description: message,
          ),
        ),
      ),
    ),
  );
}
