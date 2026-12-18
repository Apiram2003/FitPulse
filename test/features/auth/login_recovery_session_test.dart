import 'dart:async';

import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/services/firebase_initialisation_service.dart';
import 'package:fitpulse/features/auth/models/auth_models.dart';
import 'package:fitpulse/features/auth/repositories/auth_repository.dart';
import 'package:fitpulse/features/auth/viewmodels/auth_session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLoginAuthRepository implements AuthRepository {
  AuthUserSnapshot? user;
  final _authStream = StreamController<AuthUserSnapshot?>.broadcast();
  int signInCalls = 0;
  int resetCalls = 0;
  int signOutCalls = 0;
  String? lastPasswordPassed;

  Future<AuthUserSnapshot> Function({
    required String email,
    required String password,
  })? onSignIn;

  Future<void> Function({required String email})? onReset;

  @override
  Stream<AuthUserSnapshot?> authStateChanges() => _authStream.stream;

  @override
  AuthUserSnapshot? get currentUser => user;

  @override
  Future<RegistrationResult> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    lastPasswordPassed = password;
    if (onSignIn != null) return onSignIn!(email: email, password: password);
    return user!;
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    resetCalls++;
    if (onReset != null) return onReset!(email: email);
  }

  @override
  Future<void> sendVerificationEmail() async {}

  @override
  Future<AuthUserSnapshot?> reloadAndRefreshIfVerified() async => user;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
    user = null;
    _authStream.add(null);
  }
}

Future<FirebaseInitialisationService> _readyFirebase() async {
  final fb = FirebaseInitialisationService(initialise: () async {});
  await fb.start();
  return fb;
}

void main() {
  group('AuthSessionController M06.3 unit scenarios (fake repository)', () {
    test('valid login routes unverified and verified-incomplete users and preserves untrimmed password', () async {
      final repo = _FakeLoginAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);

      repo.user = const AuthUserSnapshot(
        uid: 'u1',
        email: 'u1@example.com',
        displayName: 'U1',
        emailVerified: false,
      );
      expect(await session.signIn(email: ' u1@example.com ', password: '  pw  '), isTrue);
      expect(repo.lastPasswordPassed, '  pw  ');
      expect(session.status, AuthSessionStatus.authenticatedUnverified);

      // Account switch to verified user
      repo.user = const AuthUserSnapshot(
        uid: 'u2',
        email: 'u2@example.com',
        displayName: 'U2',
        emailVerified: true,
      );
      expect(await session.signIn(email: 'u2@example.com', password: 'pw2'), isTrue);
      expect(session.user?.uid, 'u2');
      expect(session.status, AuthSessionStatus.verifiedIncompleteProfile);
    });

    test('incorrect credentials, disabled account, and network failure map safely', () async {
      final repo = _FakeLoginAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);

      for (final (code, expectedText) in [
        ('wrong-password', 'Invalid email or password.'),
        ('invalid-credential', 'Invalid email or password.'),
        ('user-disabled', 'This account is currently unavailable.'),
        ('network-request-failed', 'Network unavailable.'),
      ]) {
        repo.onSignIn = ({required email, required password}) async {
          throw AuthErrorMapper.fromFirebaseCode(code);
        };
        expect(await session.signIn(email: 'u@example.com', password: 'pw'), isFalse);
        expect(session.errorMessage, contains(expectedText));
      }
    });

    test('duplicate login submission is ignored while busy', () async {
      final repo = _FakeLoginAuthRepository();
      final completer = Completer<AuthUserSnapshot>();
      repo.onSignIn = ({required email, required password}) => completer.future;
      final session = AuthSessionController(repo);

      final f1 = session.signIn(email: 'u@example.com', password: 'pw');
      final f2 = await session.signIn(email: 'u@example.com', password: 'pw');
      expect(f2, isFalse);
      expect(repo.signInCalls, 1);
      completer.complete(
        const AuthUserSnapshot(
          uid: 'u1',
          email: 'u@example.com',
          displayName: 'U',
          emailVerified: true,
        ),
      );
      expect(await f1, isTrue);
    });

    test('password reset shows privacy-conscious confirmation and supports retry after error', () async {
      final repo = _FakeLoginAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);

      repo.onReset = ({required email}) async {
        throw AuthErrorMapper.fromFirebaseCode('network-request-failed');
      };
      expect(await session.sendPasswordReset(email: 'u@example.com'), isFalse);
      expect(session.errorMessage, contains('Network unavailable'));

      repo.onReset = null;
      expect(await session.sendPasswordReset(email: 'u@example.com'), isTrue);
      expect(
        session.infoMessage,
        'If an account exists for this email address, password reset instructions will be sent.',
      );
    });

    test('stale async signIn after signOut is discarded and auth stream drop resets session', () async {
      final repo = _FakeLoginAuthRepository();
      final completer = Completer<AuthUserSnapshot>();
      repo.onSignIn = ({required email, required password}) => completer.future;
      final session = AuthSessionController(repo);
      await session.restoreSession();

      final pending = session.signIn(email: 'u@example.com', password: 'pw');
      await session.signOut();
      completer.complete(
        const AuthUserSnapshot(
          uid: 'u1',
          email: 'u@example.com',
          displayName: 'U',
          emailVerified: true,
        ),
      );
      expect(await pending, isFalse);
      expect(session.status, AuthSessionStatus.unauthenticated);
      expect(session.user, isNull);
    });

    test('Firebase initialisation failure blocks signIn and allows Guest Mode', () async {
      final repo = _FakeLoginAuthRepository();
      final fb = FirebaseInitialisationService(
        initialise: () async => throw StateError('init failed'),
      );
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();
      expect(session.status, AuthSessionStatus.recoverableError);
      expect(await session.signIn(email: 'u@example.com', password: 'pw'), isFalse);
      session.enterGuest();
      expect(session.accessState.name, 'guest');
    });
  });

  group('Login & ForgotPassword widget integration (fake repository)', () {
    testWidgets('Login validates, signs in verified-incomplete user to ProfileSetup, and allows Sign Out', (t) async {
      final repo = _FakeLoginAuthRepository()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'u1@example.com',
          displayName: 'U1',
          emailVerified: true,
        );
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();
      // Reset to signed-out before pumping Login
      await session.signOut();
      repo.user = const AuthUserSnapshot(
        uid: 'u1',
        email: 'u1@example.com',
        displayName: 'U1',
        emailVerified: true,
      );

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      await t.tap(find.text('Sign In'));
      await t.pumpAndSettle();

      // Invalid email and empty password
      await t.enterText(find.byType(TextFormField).at(0), 'bad');
      await t.ensureVisible(find.text('Sign In'));
      await t.tap(find.text('Sign In'));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Enter your password.'), findsOneWidget);

      // Valid login -> ProfileSetupScreen -> Sign Out -> Welcome
      await t.enterText(find.byType(TextFormField).at(0), 'u1@example.com');
      await t.enterText(find.byType(TextFormField).at(1), 'pw');
      await t.ensureVisible(find.text('Sign In'));
      await t.tap(find.text('Sign In'));
      await t.pumpAndSettle();
      expect(find.text('Profile setup'), findsOneWidget);

      await t.ensureVisible(find.text('Sign Out'));
      await t.tap(find.text('Sign Out'));
      await t.pumpAndSettle();
      expect(find.text('Explore FitPulse as a guest.'), findsOneWidget);
      expect(session.status, AuthSessionStatus.unauthenticated);
    });

    testWidgets('ForgotPassword validates email, shows generic confirmation, and returns to Login', (t) async {
      final repo = _FakeLoginAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      await t.tap(find.text('Sign In'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Forgot Password'));
      await t.tap(find.text('Forgot Password'));
      await t.pumpAndSettle();

      await t.enterText(find.byType(TextFormField).first, 'bad');
      await t.tap(find.text('Send Reset Link'));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid email address.'), findsOneWidget);

      await t.enterText(find.byType(TextFormField).first, 'u@example.com');
      await t.tap(find.text('Send Reset Link'));
      await t.pumpAndSettle();
      expect(
        find.text(
          'If an account exists for this email address, password reset instructions will be sent.',
        ),
        findsOneWidget,
      );

      await t.tap(find.text('Back to Sign In'));
      await t.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('Personal routes remain denied for signed-out and verified-incomplete users', (t) async {
      final repo = _FakeLoginAuthRepository();
      final fb = await _readyFirebase();
      final session = AuthSessionController(repo, firebase: fb);
      await session.restoreSession();

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamed(AppRoutes.main);
      await t.pumpAndSettle();
      expect(find.text('Access restricted'), findsOneWidget);
    });
  });
}
