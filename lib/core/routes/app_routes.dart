abstract final class AppRoutes {
  // Startup opens Welcome directly.
  static const welcome = '/';
  static const main = '/main';
  static const appearance = '/appearance';
  static const exerciseLibrary = '/exercise-library';
  static const workoutTemplates = '/workout-templates';
  static const workoutHistory = '/workout-history';
  static const foodLibrary = '/food-library';
  static const mealPlanner = '/meal-planner';
  static const favouriteFoods = '/favourite-foods';
  static const nutritionHistory = '/nutrition-history';
  static const bmiCalculator = '/bmi-calculator';
  static const weightHistory = '/weight-history';
  static const waterDashboard = '/water-intake';
  static const waterHistory = '/water-history';
  static const sleepDashboard = '/sleep-tracking';
  static const sleepHistory = '/sleep-history';
  static const goals = '/goals';
  static const goalHistory = '/goal-history';
  static const analytics = '/analytics';
  static const settings = '/settings';
  static const profile = '/profile';
  static const accountSecurity = '/account-security';
  static const reports = '/reports';
  static const reminders = '/reminders';
  static const sync = '/sync';

  // Presentation only. Verification and profile setup are guarded.
  static const login = '/login';
  static const registration = '/register';
  static const verifyEmail = '/verify-email';
  static const profileSetup = '/profile-setup';
  static const forgotPassword = '/forgot-password';
  static const auth = {
    login,
    registration,
    forgotPassword,
    verifyEmail,
    profileSetup,
  };
  // Reserved destinations.
  static const help = '/help';
  static const about = '/about';
  static const termsOfService = '/terms-of-service';
  static const privacyPolicy = '/privacy-policy';
  static const legal = {termsOfService, privacyPolicy};
  static const personal = {
    profile: 'Profile',
    reports: 'PDF Reports',
    sync: 'Sync Centre',
    reminders: 'Notifications and Reminders',
  };
  static const Map<String, String> unavailable = {};
}
