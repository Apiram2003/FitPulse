import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/routes/route_guard.dart';
import '../../../core/services/firebase_initialisation_service.dart';
import '../../profile/models/user_profile.dart';
import '../../profile/repositories/profile_repository.dart';
import '../models/auth_models.dart';
import '../repositories/auth_repository.dart';

enum AuthSessionStatus {
  initialising,
  unauthenticated,
  guest,
  authenticatedUnverified,
  verifiedIncompleteProfile,
  verifiedCompletedProfile,
  recoverableError,
}

class AuthSessionController extends ChangeNotifier {
  AuthSessionController(
    this._repository, {
    ProfileRepository? profileRepository,
    FirebaseInitialisationService? firebase,
    this.resendCooldown = const Duration(seconds: 60),
    DateTime Function()? now,
  }) : _profileRepo = profileRepository,
       _firebaseService = firebase,
       _now = now ?? DateTime.now;

  final AuthRepository _repository;
  final ProfileRepository? _profileRepo;
  final FirebaseInitialisationService? _firebaseService;
  final Duration resendCooldown;
  final DateTime Function() _now;

  AuthSessionStatus _status = AuthSessionStatus.initialising;
  AuthSessionStatus get status => _status;

  AuthUserSnapshot? _user;
  AuthUserSnapshot? get user => _user;

  UserProfile? _profile;
  UserProfile? get profile => _profile;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _infoMessage;
  String? get infoMessage => _infoMessage;

  bool _termsAcceptedInSession = false;
  bool get termsAcceptedInSession => _termsAcceptedInSession;
  String get termsVersion => '1.0';

  DateTime? _lastVerificationSentAt;
  int _generation = 0;
  StreamSubscription<AuthUserSnapshot?>? _authSub;

  void _ensureAuthObserver() {
    _authSub ??= _repository.authStateChanges().listen((snapshot) {
      if (_isBusy || _status == AuthSessionStatus.guest) return;
      if (snapshot == null || snapshot.isAnonymous) {
        if (_user != null ||
            _status == AuthSessionStatus.authenticatedUnverified ||
            _status == AuthSessionStatus.verifiedIncompleteProfile ||
            _status == AuthSessionStatus.verifiedCompletedProfile) {
          _user = null;
          _profile = null;
          _termsAcceptedInSession = false;
          _lastVerificationSentAt = null;
          _status = AuthSessionStatus.unauthenticated;
          notifyListeners();
        }
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  AccessState get accessState {
    switch (_status) {
      case AuthSessionStatus.guest:
        return AccessState.guest;
      case AuthSessionStatus.authenticatedUnverified:
        return AccessState.verificationRequired;
      case AuthSessionStatus.verifiedIncompleteProfile:
        return AccessState.profileIncomplete;
      case AuthSessionStatus.verifiedCompletedProfile:
        return AccessState.eligible;
      case AuthSessionStatus.initialising:
      case AuthSessionStatus.unauthenticated:
      case AuthSessionStatus.recoverableError:
        return AccessState.visitor;
    }
  }

  int get remainingCooldownSeconds {
    final sentAt = _lastVerificationSentAt;
    if (sentAt == null) return 0;
    final elapsed = _now().difference(sentAt);
    final remaining = resendCooldown - elapsed;
    if (remaining <= Duration.zero) return 0;
    return remaining.inSeconds + (remaining.inMilliseconds % 1000 > 0 ? 1 : 0);
  }

  void clearMessages() {
    if (_errorMessage == null && _infoMessage == null) return;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    final gen = _generation;
    _status = AuthSessionStatus.initialising;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    final fb = _firebaseService;
    if (fb != null) {
      if (fb.status == FirebaseStatus.initialising) {
        final done = Completer<void>();
        void onChanged() {
          if (fb.status != FirebaseStatus.initialising && !done.isCompleted) {
            done.complete();
          }
        }

        fb.addListener(onChanged);
        unawaited(fb.start());
        try {
          if (fb.status == FirebaseStatus.initialising) {
            await done.future;
          }
        } finally {
          fb.removeListener(onChanged);
        }
      }
      if (gen != _generation) return;
      if (fb.status == FirebaseStatus.failed) {
        _status = AuthSessionStatus.recoverableError;
        _errorMessage =
            'Cloud services are currently unavailable. You can retry or continue as Guest.';
        notifyListeners();
        return;
      }
    }

    _ensureAuthObserver();
    try {
      final current = _repository.currentUser;
      if (gen != _generation) return;
      if (current == null || current.isAnonymous) {
        _user = null;
        _profile = null;
        _status = AuthSessionStatus.unauthenticated;
      } else {
        AuthUserSnapshot? refreshed;
        try {
          refreshed = await _repository.reloadAndRefreshIfVerified();
        } on AuthFailure catch (e) {
          if ((e.code == AuthExceptionCode.networkRequestFailed ||
                  e.code == AuthExceptionCode.unknown) &&
              current.emailVerified) {
            refreshed = current;
          } else {
            rethrow;
          }
        }
        if (gen != _generation) return;
        _user = refreshed;
        if (refreshed == null || refreshed.isAnonymous) {
          _profile = null;
          _status = AuthSessionStatus.unauthenticated;
        } else if (!refreshed.emailVerified) {
          _profile = null;
          _status = AuthSessionStatus.authenticatedUnverified;
        } else {
          await _resolveVerifiedProfile(refreshed, gen);
        }
      }
    } on AuthFailure catch (e) {
      if (gen != _generation) return;
      if (e.code == AuthExceptionCode.sessionExpired) {
        _user = null;
        _status = AuthSessionStatus.unauthenticated;
      } else {
        _status = AuthSessionStatus.recoverableError;
        _errorMessage = e.message;
      }
    } catch (_) {
      if (gen != _generation) return;
      _status = AuthSessionStatus.recoverableError;
      _errorMessage = 'Unable to restore session.';
    }
    notifyListeners();
  }

  Future<void> _resolveVerifiedProfile(
    AuthUserSnapshot verifiedUser,
    int gen,
  ) async {
    final repo = _profileRepo;
    if (repo == null) {
      _status = AuthSessionStatus.verifiedIncompleteProfile;
      return;
    }
    try {
      final loaded = await repo.fetchProfile(verifiedUser.uid);
      if (gen != _generation) return;
      _profile = loaded;
      _status = (loaded != null && loaded.profileCompleted)
          ? AuthSessionStatus.verifiedCompletedProfile
          : AuthSessionStatus.verifiedIncompleteProfile;
    } on ProfileFailure catch (e) {
      if (gen != _generation) return;
      _profile = null;
      _status = AuthSessionStatus.recoverableError;
      _errorMessage = e.message;
    } catch (_) {
      if (gen != _generation) return;
      _profile = null;
      _status = AuthSessionStatus.recoverableError;
      _errorMessage = 'Unable to load your profile right now.';
    }
  }

  void enterGuest() {
    _generation++;
    _user = null;
    _profile = null;
    _termsAcceptedInSession = false;
    _lastVerificationSentAt = null;
    _errorMessage = null;
    _infoMessage = null;
    _isBusy = false;
    _status = AuthSessionStatus.guest;
    notifyListeners();
  }

  void exitGuest() {
    if (_status != AuthSessionStatus.guest) return;
    _generation++;
    _user = null;
    _profile = null;
    _errorMessage = null;
    _infoMessage = null;
    _isBusy = false;
    _status = AuthSessionStatus.unauthenticated;
    notifyListeners();
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    required bool acceptedTerms,
  }) async {
    if (_isBusy) return false;
    if (!acceptedTerms) {
      _errorMessage = 'Accept the terms and privacy policy to continue.';
      notifyListeners();
      return false;
    }
    final fb = _firebaseService;
    if (fb != null && fb.status != FirebaseStatus.initialised) {
      _errorMessage =
          'Cloud services are currently unavailable. Please retry.';
      notifyListeners();
      return false;
    }

    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    _ensureAuthObserver();
    try {
      final result = await _repository.registerWithEmailAndPassword(
        fullName: fullName,
        email: email,
        password: password,
      );
      if (gen != _generation) return false;

      _user = result.user;
      _termsAcceptedInSession = true;
      if (result.verificationEmailSent) {
        _lastVerificationSentAt = _now();
        _infoMessage = 'Verification email sent to ${result.user.email ?? email.trim()}.';
      } else {
        _errorMessage = result.warningMessage;
      }
      _status = result.user.emailVerified
          ? AuthSessionStatus.verifiedIncompleteProfile
          : AuthSessionStatus.authenticatedUnverified;
      return true;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage = 'Unable to complete registration. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> resendVerificationEmail() async {
    if (_isBusy) return false;
    final remaining = remainingCooldownSeconds;
    if (remaining > 0) {
      _errorMessage =
          'Please wait ${remaining}s before requesting another verification email.';
      _infoMessage = null;
      notifyListeners();
      return false;
    }

    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    _ensureAuthObserver();
    try {
      await _repository.sendVerificationEmail();
      if (gen != _generation) return false;
      _lastVerificationSentAt = _now();
      _infoMessage = 'Verification email sent. Check your inbox.';
      return true;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      if (e.code == AuthExceptionCode.sessionExpired) {
        _user = null;
        _status = AuthSessionStatus.unauthenticated;
      }
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage = 'Could not send verification email. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> checkVerification() async {
    if (_isBusy) return false;
    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    _ensureAuthObserver();
    try {
      final refreshed = await _repository.reloadAndRefreshIfVerified();
      if (gen != _generation) return false;
      _user = refreshed;
      if (refreshed == null || refreshed.isAnonymous) {
        _status = AuthSessionStatus.unauthenticated;
        _errorMessage = 'Your session has expired. Please sign in again.';
        return false;
      }
      if (refreshed.emailVerified) {
        await _resolveVerifiedProfile(refreshed, gen);
        if (gen != _generation) return false;
        if (_status == AuthSessionStatus.recoverableError) return false;
        _infoMessage = 'Email verified.';
        return true;
      }
      _status = AuthSessionStatus.authenticatedUnverified;
      _infoMessage =
          'Your email is not verified yet. Please open the verification link in your inbox and try again.';
      return false;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      if (e.code == AuthExceptionCode.sessionExpired) {
        _user = null;
        _status = AuthSessionStatus.unauthenticated;
      }
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage = 'Unable to check verification status. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    if (_isBusy) return false;
    final fb = _firebaseService;
    if (fb != null && fb.status != FirebaseStatus.initialised) {
      _errorMessage =
          'Cloud services are currently unavailable. Please retry.';
      notifyListeners();
      return false;
    }

    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    // Clear any prior user-scoped in-memory state before account switch.
    _user = null;
    _profile = null;
    _termsAcceptedInSession = false;
    _lastVerificationSentAt = null;
    notifyListeners();

    _ensureAuthObserver();
    try {
      final signedIn = await _repository.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (gen != _generation) return false;
      _user = signedIn;
      if (!signedIn.emailVerified) {
        _status = AuthSessionStatus.authenticatedUnverified;
        return true;
      }
      await _resolveVerifiedProfile(signedIn, gen);
      if (gen != _generation) return false;
      return _status != AuthSessionStatus.recoverableError;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage = 'Unable to sign in right now. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> sendPasswordReset({required String email}) async {
    if (_isBusy) return false;
    final fb = _firebaseService;
    if (fb != null && fb.status != FirebaseStatus.initialised) {
      _errorMessage =
          'Cloud services are currently unavailable. Please retry.';
      notifyListeners();
      return false;
    }

    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    _ensureAuthObserver();
    try {
      await _repository.sendPasswordResetEmail(email: email);
      if (gen != _generation) return false;
      _infoMessage =
          'If an account exists for this email address, password reset instructions will be sent.';
      return true;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage =
          'Unable to process your request right now. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<bool> completeProfile({
    required String fullName,
    required DateTime dateOfBirth,
    String? gender,
    required double heightCm,
    required double weightKg,
    required String fitnessObjective,
    required String experienceLevel,
    required String activityLevel,
    required String workoutLocation,
    required List<String> preferredWorkoutDays,
    TimeOfDay? preferredWorkoutTime,
    bool explicitTermsAccepted = false,
  }) async {
    if (_isBusy) return false;
    if (!(_termsAcceptedInSession || explicitTermsAccepted)) {
      _errorMessage = 'Accept the terms and privacy policy to continue.';
      notifyListeners();
      return false;
    }
    final fb = _firebaseService;
    if (fb != null && fb.status != FirebaseStatus.initialised) {
      _errorMessage = 'Cloud services are currently unavailable. Please retry.';
      notifyListeners();
      return false;
    }
    final repo = _profileRepo;
    final currentUser = _user;
    if (repo == null ||
        currentUser == null ||
        currentUser.isAnonymous ||
        !currentUser.emailVerified ||
        currentUser.email == null) {
      _errorMessage = 'Verified account session required.';
      notifyListeners();
      return false;
    }

    final gen = _generation;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();

    try {
      final refreshed = await _repository.reloadAndRefreshIfVerified();
      if (gen != _generation) return false;
      if (refreshed == null ||
          refreshed.isAnonymous ||
          !refreshed.emailVerified ||
          refreshed.email == null) {
        _errorMessage = 'Email verification required before completing profile.';
        return false;
      }

      final completed = await repo.completeOnboarding(
        profile: UserProfile(
          uid: refreshed.uid,
          fullName: fullName.trim(),
          email: refreshed.email!,
          dateOfBirth: ProfileContracts.formatLocalDate(dateOfBirth),
          gender: gender,
          heightCm: heightCm,
          fitnessObjective: fitnessObjective,
          experienceLevel: experienceLevel,
          activityLevel: activityLevel,
          workoutLocation: workoutLocation,
          preferredWorkoutDays: preferredWorkoutDays,
          preferredWorkoutTime: preferredWorkoutTime == null
              ? null
              : ProfileContracts.formatTime24h(preferredWorkoutTime),
          profileCompleted: true,
          termsVersion: ProfileContracts.termsVersion,
        ),
        weightKg: weightKg,
        recordedAt: _now(),
      );
      if (gen != _generation) return false;
      _user = refreshed;
      _profile = completed;
      _termsAcceptedInSession = true;
      _status = AuthSessionStatus.verifiedCompletedProfile;
      return true;
    } on AuthFailure catch (e) {
      if (gen != _generation) return false;
      _errorMessage = e.message;
      return false;
    } on ProfileFailure catch (e) {
      if (gen != _generation) return false;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      if (gen != _generation) return false;
      _errorMessage = 'Unable to save your profile right now. Please try again.';
      return false;
    } finally {
      if (gen == _generation) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> signOut() async {
    _generation++;
    _isBusy = false;
    _user = null;
    _profile = null;
    _termsAcceptedInSession = false;
    _lastVerificationSentAt = null;
    _errorMessage = null;
    _infoMessage = null;
    _status = AuthSessionStatus.unauthenticated;
    notifyListeners();
    _ensureAuthObserver();
    try {
      await _repository.signOut();
    } catch (_) {
      // Local session is already cleared; ignore remote signOut errors.
    }
  }

  Future<void> updateProfileHeight(double heightCm) async {
    final uid = _user?.uid;
    final repo = _profileRepo;
    final current = _profile;
    if (uid == null || repo == null || current == null) {
      throw StateError('Signed-in completed profile is required.');
    }
    await repo.updateHeightCm(uid, heightCm);
    _profile = UserProfile(
      uid: current.uid,
      fullName: current.fullName,
      email: current.email,
      dateOfBirth: current.dateOfBirth,
      gender: current.gender,
      heightCm: heightCm,
      fitnessObjective: current.fitnessObjective,
      experienceLevel: current.experienceLevel,
      activityLevel: current.activityLevel,
      workoutLocation: current.workoutLocation,
      preferredWorkoutDays: current.preferredWorkoutDays,
      preferredWorkoutTime: current.preferredWorkoutTime,
      profileCompleted: current.profileCompleted,
      termsVersion: current.termsVersion,
    );
    notifyListeners();
  }

  Future<bool> updateProfileDetails(UserProfile updated) async {
    final uid = _user?.uid;
    final repo = _profileRepo;
    final current = _profile;
    if (uid == null || repo == null || current == null || uid != updated.uid) {
      _errorMessage = 'Signed-in completed profile is required.';
      notifyListeners();
      return false;
    }
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final saved = await repo.updateProfile(updated);
      _profile = saved;
      return true;
    } on ProfileFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to update your profile right now.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isBusy) return false;
    _isBusy = true;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
    try {
      await _repository.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _infoMessage = 'Password updated successfully.';
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to update password right now. Please try again.';
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}
