abstract final class AppRoutes {
  // Startup opens Welcome directly.
  static const welcome = '/';
  static const main = '/main';
  static const appearance = '/appearance';

  // Reserved. Only explanatory messages are available at this stage.
  static const login = '/login';
  static const registration = '/register';
  static const verifyEmail = '/verify-email';
  static const profileSetup = '/profile-setup';
  static const forgotPassword = '/forgot-password';
  static const help = '/help';
  static const about = '/about';
  static const personal = {
    '/profile': 'Profile',
    '/goals': 'Fitness Goals',
    '/analytics': 'Analytics',
    '/reports': 'PDF Reports',
    '/sync': 'Sync Centre',
    '/reminders': 'Notifications and Reminders',
  };
  static const unavailable = {
    login: 'Sign In',
    registration: 'Create Account',
    forgotPassword: 'Forgot password',
    verifyEmail: 'Email verification',
    profileSetup: 'Profile setup',
    help: 'Help and Support',
    about: 'About FitPulse',
    ...personal,
  };
}
