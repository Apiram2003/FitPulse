import 'dart:async';

import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/services/firebase_initialisation_service.dart';
import 'package:fitpulse/features/auth/models/auth_models.dart';
import 'package:fitpulse/features/auth/repositories/auth_repository.dart';
import 'package:fitpulse/features/auth/viewmodels/auth_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepository implements AuthRepository {
  AuthUserSnapshot? user;
  int registerCalls = 0;
  int resendCalls = 0;
  int reloadCalls = 0;
  int signOutCalls = 0;

  Future<RegistrationResult> Function({
    required String fullName,
    required String email,
    required String password,
  })? onRegister;

  Future<void> Function()? onSendVerification;
  Future<AuthUserSnapshot?> Function()? onReload;

  @override
  Stream<AuthUserSnapshot?> authStateChanges() => Stream.value(user);

  @override
  AuthUserSnapshot? get currentUser => user;

  @override
  Future<RegistrationResult> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registerCalls++;
    if (onRegister != null) {
      return onRegister!(fullName: fullName, email: email, password: password);
    }
    user = AuthUserSnapshot(
      uid: 'uid-1',
      email: email.trim(),
      displayName: fullName.trim(),
      emailVerified: false,
    );
    return RegistrationResult(user: user!, verificationEmailSent: true);
  }

  @override
  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}

  @override
  Future<void> sendVerificationEmail() async {
    resendCalls++;
    if (onSendVerification != null) return onSendVerification!();
  }

  @override
  Future<AuthUserSnapshot?> reloadAndRefreshIfVerified() async {
    reloadCalls++;
    if (onReload != null) return onReload!();
    return user;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
    user = null;
  }
}

Future<FirebaseInitialisationService> _readyFirebase() async {
  final fb = FirebaseInitialisationService(initialise: () async {});
  await fb.start();
  return fb;
}

void main() {
  group('AuthSessionController unit scenarios (fake repository)', () {
    test('valid registration transitions to authenticatedUnverified with consent', () async {
      final repo = _FakeAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);

      final ok = await session.register(
        fullName: 'Test User',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      expect(ok, isTrue);
      expect(session.status, AuthSessionStatus.authenticatedUnverified);
      expect(session.user?.email, 'user@example.com');
      expect(session.termsAcceptedInSession, isTrue);
      expect(session.termsVersion, '1.0');
    });

    test('terms not accepted is rejected without calling repository', () async {
      final repo = _FakeAuthRepository();
      final session = AuthSessionController(repo);
      final ok = await session.register(
        fullName: 'Test User',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: false,
      );
      expect(ok, isFalse);
      expect(repo.registerCalls, 0);
      expect(session.errorMessage, contains('Accept the terms'));
    });

    test('duplicate registration submission is ignored while busy', () async {
      final repo = _FakeAuthRepository();
      final completer = Completer<RegistrationResult>();
      repo.onRegister = ({required fullName, required email, required password}) =>
          completer.future;
      final session = AuthSessionController(repo);

      final first = session.register(
        fullName: 'Test',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      final second = await session.register(
        fullName: 'Test',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      expect(second, isFalse);
      expect(repo.registerCalls, 1);

      completer.complete(
        RegistrationResult(
          user: const AuthUserSnapshot(
            uid: 'u1',
            email: 'user@example.com',
            displayName: 'Test',
            emailVerified: false,
          ),
          verificationEmailSent: true,
        ),
      );
      expect(await first, isTrue);
    });

    test('account creation failure exposes safe mapped error', () async {
      final repo = _FakeAuthRepository()
        ..onRegister = ({required fullName, required email, required password}) async {
          throw AuthErrorMapper.fromFirebaseCode('email-already-in-use');
        };
      final session = AuthSessionController(repo);
      final ok = await session.register(
        fullName: 'Test',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      expect(ok, isFalse);
      expect(session.status, AuthSessionStatus.initialising);
      expect(session.errorMessage, isNot(contains('FirebaseAuthException')));
      expect(session.errorMessage, contains('Unable to complete registration'));
    });

    test('verification email dispatch failure after creation preserves authenticatedUnverified', () async {
      final repo = _FakeAuthRepository()
        ..onRegister = ({required fullName, required email, required password}) async {
          return const RegistrationResult(
            user: AuthUserSnapshot(
              uid: 'u1',
              email: 'user@example.com',
              displayName: 'Test',
              emailVerified: false,
            ),
            verificationEmailSent: false,
            warningMessage: 'Account created, but we could not send the verification email.',
          );
        };
      final session = AuthSessionController(repo);
      final ok = await session.register(
        fullName: 'Test',
        email: 'user@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      expect(ok, isTrue);
      expect(session.status, AuthSessionStatus.authenticatedUnverified);
      expect(session.errorMessage, contains('could not send'));
      expect(session.remainingCooldownSeconds, 0);
    });

    test('resend verification email enforces cooldown', () async {
      var clock = DateTime(2026, 12, 17, 12, 0, 0);
      final repo = _FakeAuthRepository()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'user@example.com',
          displayName: 'Test',
          emailVerified: false,
        );
      final session = AuthSessionController(
        repo,
        resendCooldown: const Duration(seconds: 60),
        now: () => clock,
      );

      expect(await session.resendVerificationEmail(), isTrue);
      expect(repo.resendCalls, 1);
      expect(session.remainingCooldownSeconds, 60);

      // Immediate second call blocked by cooldown
      expect(await session.resendVerificationEmail(), isFalse);
      expect(repo.resendCalls, 1);
      expect(session.errorMessage, contains('wait 60s'));

      // After 60 seconds, resend succeeds again
      clock = clock.add(const Duration(seconds: 60));
      expect(await session.resendVerificationEmail(), isTrue);
      expect(repo.resendCalls, 2);
    });

    test('unverified check stays authenticatedUnverified; verified transitions to verifiedIncompleteProfile', () async {
      final repo = _FakeAuthRepository()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'user@example.com',
          displayName: 'Test',
          emailVerified: false,
        );
      final session = AuthSessionController(repo);

      expect(await session.checkVerification(), isFalse);
      expect(session.status, AuthSessionStatus.authenticatedUnverified);
      expect(session.errorMessage, isNull);
      expect(
        session.infoMessage,
        'Your email is not verified yet. Please open the verification link in your inbox and try again.',
      );

      // Resend remains available (and cooldown-protected after resend).
      expect(await session.resendVerificationEmail(), isTrue);
      expect(await session.resendVerificationEmail(), isFalse);
      expect(session.errorMessage, contains('Please wait'));

      repo.user = const AuthUserSnapshot(
        uid: 'u1',
        email: 'user@example.com',
        displayName: 'Test',
        emailVerified: true,
      );
      expect(await session.checkVerification(), isTrue);
      expect(session.status, AuthSessionStatus.verifiedIncompleteProfile);
    });

    test('verification error handling distinguishes network, expired, disabled, and unknown failures', () async {
      final repo = _FakeAuthRepository();
      final session = AuthSessionController(repo);

      repo.onReload = () async {
        throw AuthErrorMapper.fromFirebaseCode('user-token-expired');
      };
      expect(await session.checkVerification(), isFalse);
      expect(session.status, AuthSessionStatus.unauthenticated);
      expect(session.errorMessage, contains('session has expired'));

      repo.onReload = () async {
        throw AuthErrorMapper.fromFirebaseCode('user-disabled');
      };
      expect(await session.checkVerification(), isFalse);
      expect(session.errorMessage, contains('unavailable'));

      repo.onReload = () async {
        throw AuthErrorMapper.fromFirebaseCode('internal-error');
      };
      expect(await session.checkVerification(), isFalse);
      expect(
        session.errorMessage,
        'Unable to complete this request. Please try again.',
      );
    });

    test('network failure during verification exposes safe error', () async {
      final repo = _FakeAuthRepository()
        ..onReload = () async {
          throw AuthErrorMapper.fromFirebaseCode('network-request-failed');
        };
      final session = AuthSessionController(repo);
      expect(await session.checkVerification(), isFalse);
      expect(session.errorMessage, contains('Network unavailable'));
    });

    test('session restoration resolves unauthenticated, unverified, and verifiedIncompleteProfile', () async {
      final repo = _FakeAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);

      await session.restoreSession();
      expect(session.status, AuthSessionStatus.unauthenticated);

      repo.user = const AuthUserSnapshot(
        uid: 'u1',
        email: 'u@example.com',
        displayName: 'U',
        emailVerified: false,
      );
      await session.restoreSession();
      expect(session.status, AuthSessionStatus.authenticatedUnverified);

      repo.user = const AuthUserSnapshot(
        uid: 'u1',
        email: 'u@example.com',
        displayName: 'U',
        emailVerified: true,
      );
      await session.restoreSession();
      expect(session.status, AuthSessionStatus.verifiedIncompleteProfile);
    });

    test('signOut protects against stale async operations', () async {
      final repo = _FakeAuthRepository();
      final completer = Completer<RegistrationResult>();
      repo.onRegister = ({required fullName, required email, required password}) =>
          completer.future;
      final session = AuthSessionController(repo);

      final pending = session.register(
        fullName: 'Test',
        email: 'u@example.com',
        password: 'password123',
        acceptedTerms: true,
      );
      await session.signOut();
      expect(session.status, AuthSessionStatus.unauthenticated);

      completer.complete(
        const RegistrationResult(
          user: AuthUserSnapshot(
            uid: 'u1',
            email: 'u@example.com',
            displayName: 'Test',
            emailVerified: false,
          ),
          verificationEmailSent: true,
        ),
      );
      expect(await pending, isFalse);
      expect(session.status, AuthSessionStatus.unauthenticated);
      expect(session.user, isNull);
    });

    test('Firebase initialisation failure sets recoverableError and keeps Guest Mode', () async {
      final repo = _FakeAuthRepository();
      final fb = FirebaseInitialisationService(
        initialise: () async => throw StateError('init failed'),
      );
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();
      expect(session.status, AuthSessionStatus.recoverableError);

      session.enterGuest();
      expect(session.status, AuthSessionStatus.guest);
      expect(repo.user, isNull);
    });
  });

  group('Widget & navigation guard integration (fake repository)', () {
    testWidgets('Full registration -> email verification -> profile setup flow and route guards', (t) async {
      final repo = _FakeAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      await t.tap(find.text('Create Account'));
      await t.pumpAndSettle();

      // Invalid name, email, short password, mismatch, unaccepted terms
      await t.ensureVisible(find.text('Register'));
      await t.tap(find.text('Register'));
      await t.pumpAndSettle();
      expect(find.text('This field is required.'), findsOneWidget);
      expect(find.text('Enter your email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);
      expect(find.text('Accept the terms and privacy policy to continue.'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await t.enterText(fields.at(1), 'bad-email');
      await t.ensureVisible(find.text('Register'));
      await t.tap(find.text('Register'));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await t.enterText(fields.at(0), 'R. Apiram');
      await t.enterText(fields.at(1), 'apiram@example.com');
      await t.enterText(fields.at(2), 'password123');
      await t.enterText(fields.at(3), 'password123');
      await t.ensureVisible(find.byType(CheckboxListTile));
      await t.tap(find.byType(CheckboxListTile));
      await t.ensureVisible(find.text('Register'));
      await t.tap(find.text('Register'));
      await t.pumpAndSettle();

      // Landed on EmailVerificationScreen
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.text('apiram@example.com'), findsOneWidget);

      // Unverified user denied /main and /profile
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed(AppRoutes.main);
      await t.pumpAndSettle();
      expect(find.text('Access restricted'), findsOneWidget);
      nav.pop();
      await t.pumpAndSettle();

      // Simulate email verified -> Check -> lands on ProfileSetupScreen
      repo.user = const AuthUserSnapshot(
        uid: 'uid-1',
        email: 'apiram@example.com',
        displayName: 'R. Apiram',
        emailVerified: true,
      );
      await t.tap(find.text("I've verified my email"));
      await t.pumpAndSettle();
      expect(find.text('Profile setup'), findsOneWidget);

      // Verified-but-incomplete user still denied /main
      final nav2 = t.state<NavigatorState>(find.byType(Navigator));
      nav2.pushNamed(AppRoutes.main);
      await t.pumpAndSettle();
      expect(find.text('Access restricted'), findsOneWidget);
    });
  });
}
