import 'app_routes.dart';

enum AccessState {
  visitor,
  guest,
  verificationRequired,
  profileIncomplete,
  eligible,
  unknown,
}

abstract final class RouteGuard {
  static bool allows(String? route, AccessState state) {
    switch (route) {
      case AppRoutes.welcome:
      case AppRoutes.appearance:
      case AppRoutes.login:
      case AppRoutes.registration:
      case AppRoutes.forgotPassword:
      case AppRoutes.help:
      case AppRoutes.about:
      case AppRoutes.termsOfService:
      case AppRoutes.privacyPolicy:
      case AppRoutes.settings:
        return true;
      case AppRoutes.main:
      case AppRoutes.exerciseLibrary:
      case AppRoutes.workoutTemplates:
      case AppRoutes.foodLibrary:
      case AppRoutes.bmiCalculator:
      case AppRoutes.waterDashboard:
      case AppRoutes.sleepDashboard:
      case AppRoutes.goals:
      case AppRoutes.analytics:
        return state == AccessState.guest || state == AccessState.eligible;
      case AppRoutes.workoutHistory:
      case AppRoutes.mealPlanner:
      case AppRoutes.favouriteFoods:
      case AppRoutes.nutritionHistory:
      case AppRoutes.weightHistory:
      case AppRoutes.waterHistory:
      case AppRoutes.sleepHistory:
      case AppRoutes.goalHistory:
      case AppRoutes.profile:
      case AppRoutes.accountSecurity:
      case AppRoutes.reports:
      case AppRoutes.reminders:
      case AppRoutes.sync:
        return state == AccessState.eligible;
      case AppRoutes.verifyEmail:
        return state == AccessState.verificationRequired;
      case AppRoutes.profileSetup:
        return state == AccessState.profileIncomplete;
      default:
        return AppRoutes.personal.containsKey(route) &&
            state == AccessState.eligible;
    }
  }
}
