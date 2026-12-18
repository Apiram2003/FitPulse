import 'dart:async';

import 'package:fitpulse/app.dart';
import 'package:fitpulse/core/routes/app_routes.dart';
import 'package:fitpulse/core/services/firebase_initialisation_service.dart';
import 'package:fitpulse/core/utils/form_validators.dart';
import 'package:fitpulse/features/auth/models/auth_models.dart';
import 'package:fitpulse/features/auth/repositories/auth_repository.dart';
import 'package:fitpulse/features/auth/viewmodels/auth_session_controller.dart';
import 'package:fitpulse/features/profile/models/user_profile.dart';
import 'package:fitpulse/features/profile/repositories/profile_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthRepo implements AuthRepository {
  AuthUserSnapshot? user;
  @override
  Stream<AuthUserSnapshot?> authStateChanges() => Stream.value(user);
  @override
  AuthUserSnapshot? get currentUser => user;
  @override
  Future<RegistrationResult> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  }) async => throw UnimplementedError();
  @override
  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async => user!;
  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}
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
    user = null;
  }
}

class _FakeProfileRepo implements ProfileRepository {
  UserProfile? stored;
  ProfileFailure? fetchError;
  int completeCalls = 0;
  double? lastWeightKg;
  Future<UserProfile> Function()? onComplete;

  @override
  Future<UserProfile?> fetchProfile(String uid) async {
    if (fetchError != null) throw fetchError!;
    return stored;
  }

  @override
  Future<UserProfile> updateProfile(UserProfile profile) async {
    stored = profile;
    return profile;
  }

  @override
  Future<UserProfile> completeOnboarding({
    required UserProfile profile,
    required double weightKg,
    required DateTime recordedAt,
  }) async {
    completeCalls++;
    lastWeightKg = weightKg;
    if (onComplete != null) return onComplete!();
    stored = profile;
    return profile;
  }

  @override
  Future<void> updateHeightCm(String uid, double heightCm) async {
    final s = stored;
    if (s != null) {
      stored = UserProfile(
        uid: s.uid,
        fullName: s.fullName,
        email: s.email,
        dateOfBirth: s.dateOfBirth,
        gender: s.gender,
        heightCm: heightCm,
        fitnessObjective: s.fitnessObjective,
        experienceLevel: s.experienceLevel,
        activityLevel: s.activityLevel,
        workoutLocation: s.workoutLocation,
        preferredWorkoutDays: s.preferredWorkoutDays,
        preferredWorkoutTime: s.preferredWorkoutTime,
        profileCompleted: s.profileCompleted,
        termsVersion: s.termsVersion,
      );
    }
  }
}

Future<FirebaseInitialisationService> _readyFirebase() async {
  final fb = FirebaseInitialisationService(initialise: () async {});
  await fb.start();
  return fb;
}

UserProfile _completedProfile(String uid) => UserProfile(
  uid: uid,
  fullName: 'R. Apiram',
  email: 'apiram@example.com',
  dateOfBirth: '2000-05-15',
  gender: 'prefer_not_to_say',
  heightCm: 175,
  fitnessObjective: 'general_fitness',
  experienceLevel: 'beginner',
  activityLevel: 'moderate',
  workoutLocation: 'home',
  preferredWorkoutDays: const ['mon', 'wed'],
  preferredWorkoutTime: '07:30',
  profileCompleted: true,
  termsVersion: '1.0',
);

void main() {
  group('ProfileContracts & adult age validation', () {
    test('formats dates, times, and deterministic initial weight ID', () {
      expect(ProfileContracts.initialWeightRecordId('u1'), 'initial_u1');
      expect(ProfileContracts.formatLocalDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(ProfileContracts.formatTime24h(const TimeOfDay(hour: 7, minute: 5)), '07:05');
    });

    test('enforces exact 18th birthday and rejects under-18 or future dates', () {
      final today = DateTime(2026, 12, 17);
      expect(FormValidators.birthDate(DateTime(2008, 12, 17), today), isNull);
      expect(
        FormValidators.birthDate(DateTime(2008, 12, 18), today),
        'You must be at least 18 years old.',
      );
      expect(
        FormValidators.birthDate(DateTime(2027, 1, 1), today),
        'You must be at least 18 years old.',
      );
    });
  });

  group('Completed profile resolution & atomic onboarding (fake repositories)', () {
    test('concurrent Firebase start() + restoreSession() awaits initialisation cleanly', () async {
      final completer = Completer<void>();
      final fb = FirebaseInitialisationService(initialise: () => completer.future);
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo()..stored = _completedProfile('u1');
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );

      unawaited(fb.start());
      final restoreFuture = session.restoreSession();
      expect(session.status, AuthSessionStatus.initialising);

      completer.complete();
      await restoreFuture;
      expect(session.status, AuthSessionStatus.verifiedCompletedProfile);
      expect(session.profile?.fullName, 'R. Apiram');
    });

    test('failed profile read enters recoverableError instead of treating as missing', () async {
      final fb = await _readyFirebase();
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo()
        ..fetchError = const ProfileFailure('Network unavailable.');
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );

      await session.restoreSession();
      expect(session.status, AuthSessionStatus.recoverableError);
      expect(session.errorMessage, contains('Network unavailable'));
    });

    test('missing consent after restart blocks completion until explicitly accepted', () async {
      final fb = await _readyFirebase();
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo();
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );
      await session.restoreSession();
      expect(session.status, AuthSessionStatus.verifiedIncompleteProfile);
      expect(session.termsAcceptedInSession, isFalse);

      // Without explicitTermsAccepted -> denied
      final blocked = await session.completeProfile(
        fullName: 'R. Apiram',
        dateOfBirth: DateTime(2000, 5, 15),
        heightCm: 175,
        weightKg: 70,
        fitnessObjective: 'general_fitness',
        experienceLevel: 'beginner',
        activityLevel: 'moderate',
        workoutLocation: 'home',
        preferredWorkoutDays: const ['mon'],
        explicitTermsAccepted: false,
      );
      expect(blocked, isFalse);
      expect(profileRepo.completeCalls, 0);

      // With explicitTermsAccepted -> succeeds
      final ok = await session.completeProfile(
        fullName: 'R. Apiram',
        dateOfBirth: DateTime(2000, 5, 15),
        heightCm: 175,
        weightKg: 70,
        fitnessObjective: 'general_fitness',
        experienceLevel: 'beginner',
        activityLevel: 'moderate',
        workoutLocation: 'home',
        preferredWorkoutDays: const ['mon'],
        explicitTermsAccepted: true,
      );
      expect(ok, isTrue);
      expect(profileRepo.completeCalls, 1);
      expect(profileRepo.lastWeightKg, 70);
      expect(session.status, AuthSessionStatus.verifiedCompletedProfile);
    });

    test('duplicate completeProfile submission is prevented while busy and stale async after signOut is discarded', () async {
      final fb = await _readyFirebase();
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final completer = Completer<UserProfile>();
      final profileRepo = _FakeProfileRepo()..onComplete = () => completer.future;
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );
      await session.restoreSession();

      final first = session.completeProfile(
        fullName: 'R. Apiram',
        dateOfBirth: DateTime(2000, 5, 15),
        heightCm: 175,
        weightKg: 70,
        fitnessObjective: 'general_fitness',
        experienceLevel: 'beginner',
        activityLevel: 'moderate',
        workoutLocation: 'home',
        preferredWorkoutDays: const [],
        explicitTermsAccepted: true,
      );
      final second = await session.completeProfile(
        fullName: 'R. Apiram',
        dateOfBirth: DateTime(2000, 5, 15),
        heightCm: 175,
        weightKg: 70,
        fitnessObjective: 'general_fitness',
        experienceLevel: 'beginner',
        activityLevel: 'moderate',
        workoutLocation: 'home',
        preferredWorkoutDays: const [],
        explicitTermsAccepted: true,
      );
      expect(second, isFalse);
      expect(profileRepo.completeCalls, 1);

      await session.signOut();
      completer.complete(_completedProfile('u1'));
      expect(await first, isFalse);
      expect(session.status, AuthSessionStatus.unauthenticated);
      expect(session.profile, isNull);
    });
  });

  group('Widget integration: ProfileSetupScreen -> Authenticated MainNavigationScreen', () {
    testWidgets('completed profile user can access /main showing authenticated name and logout safely', (t) async {
      final fb = await _readyFirebase();
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo()..stored = _completedProfile('u1');
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );
      await session.restoreSession();

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      final nav = t.state<NavigatorState>(find.byType(Navigator));
      nav.pushNamedAndRemoveUntil(AppRoutes.main, (_) => false);
      await t.pumpAndSettle();

      expect(find.text('R. Apiram'), findsOneWidget);
      expect(find.text('Guest'), findsNothing);

      // Navigate to More -> Logout -> Confirm -> Welcome
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Logout'));
      await t.tap(find.text('Logout'));
      await t.pumpAndSettle();
      expect(find.text('Sign out?'), findsOneWidget);
      await t.tap(find.text('Logout').last);
      await t.pumpAndSettle();
      expect(find.text('Explore FitPulse as a guest.'), findsOneWidget);
      expect(session.status, AuthSessionStatus.unauthenticated);
    });

    testWidgets('WelcomeScreen auto-navigates to /main when restoreSession resolves verifiedCompletedProfile', (t) async {
      final completer = Completer<void>();
      final fb = FirebaseInitialisationService(initialise: () => completer.future);
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo()..stored = _completedProfile('u1');
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );
      unawaited(fb.start());
      unawaited(session.restoreSession());

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      expect(find.text('Explore FitPulse as a guest.'), findsOneWidget);

      completer.complete();
      await t.pumpAndSettle();
      expect(find.text('R. Apiram'), findsOneWidget);
      expect(find.text('Dashboard'), findsOneWidget);
    });

    testWidgets('WelcomeScreen displays recoverableError on profile read failure and keeps Guest available', (t) async {
      final fb = await _readyFirebase();
      final auth = _FakeAuthRepo()
        ..user = const AuthUserSnapshot(
          uid: 'u1',
          email: 'apiram@example.com',
          displayName: 'R. Apiram',
          emailVerified: true,
        );
      final profileRepo = _FakeProfileRepo()
        ..fetchError = const ProfileFailure('Network unavailable.');
      final session = AuthSessionController(
        auth,
        profileRepository: profileRepo,
        firebase: fb,
      );
      await session.restoreSession();

      await t.pumpWidget(FitPulseApp(firebase: fb, authSession: session));
      await t.pumpAndSettle();
      expect(find.text('Network unavailable.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await t.tap(find.text('Continue as Guest'));
      await t.pumpAndSettle();
      expect(find.text('Guest'), findsOneWidget);
    });
  });
}
