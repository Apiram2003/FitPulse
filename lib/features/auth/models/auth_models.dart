enum AuthExceptionCode {
  invalidEmail,
  invalidCredentials,
  weakPassword,
  emailAlreadyInUse,
  networkRequestFailed,
  tooManyRequests,
  operationNotAllowed,
  sessionExpired,
  userDisabled,
  verificationSendFailed,
  unavailable,
  unknown,
}

class AuthFailure implements Exception {
  const AuthFailure(this.code, this.message);

  final AuthExceptionCode code;
  final String message;

  @override
  String toString() => 'AuthFailure($code)';
}

class AuthUserSnapshot {
  const AuthUserSnapshot({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
    this.isAnonymous = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final bool emailVerified;
  final bool isAnonymous;
}

class RegistrationResult {
  const RegistrationResult({
    required this.user,
    required this.verificationEmailSent,
    this.warningMessage,
  });

  final AuthUserSnapshot user;
  final bool verificationEmailSent;
  final String? warningMessage;
}

abstract final class AuthErrorMapper {
  static AuthFailure fromFirebaseCode(String code) {
    switch (code) {
      case 'invalid-email':
        return const AuthFailure(
          AuthExceptionCode.invalidEmail,
          'Enter a valid email address.',
        );
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
        return const AuthFailure(
          AuthExceptionCode.invalidCredentials,
          'Invalid email or password.',
        );
      case 'weak-password':
        return const AuthFailure(
          AuthExceptionCode.weakPassword,
          'Password does not meet security requirements. Use 8 to 4096 characters.',
        );
      case 'email-already-in-use':
        return const AuthFailure(
          AuthExceptionCode.emailAlreadyInUse,
          'Unable to complete registration with this email. Try signing in or resetting your password.',
        );
      case 'network-request-failed':
        return const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      case 'too-many-requests':
        return const AuthFailure(
          AuthExceptionCode.tooManyRequests,
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'operation-not-allowed':
        return const AuthFailure(
          AuthExceptionCode.operationNotAllowed,
          'Email and password registration is currently unavailable.',
        );
      case 'user-token-expired':
      case 'invalid-user-token':
      case 'requires-recent-login':
      case 'no-current-user':
        return const AuthFailure(
          AuthExceptionCode.sessionExpired,
          'Your session has expired. Please sign in again.',
        );
      case 'user-disabled':
        return const AuthFailure(
          AuthExceptionCode.userDisabled,
          'This account is currently unavailable.',
        );
      default:
        return const AuthFailure(
          AuthExceptionCode.unknown,
          'Unable to complete this request. Please try again.',
        );
    }
  }
}
