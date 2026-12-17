import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/routes/route_guard.dart';
import '../../../core/services/firebase_initialisation_service.dart';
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
    FirebaseInitialisationService? firebase,
    this.resendCooldown = const Duration(seconds: 60),
    DateTime Function()? now,
  }) : _firebaseService = firebase,
       _now = now ?? DateTime.now;

  final AuthRepository _repository;
  final FirebaseInitialisationService? _firebaseService;
  final Duration resendCooldown;
  final DateTime Function() _now;

  AuthSessionStatus _status = AuthSessionStatus.initialising;
  AuthSessionStatus get status => _status;

  AuthUserSnapshot? _user;
  AuthUserSnapshot? get user => _user;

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
        await fb.start();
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

    try {
      final current = _repository.currentUser;
      if (gen != _generation) return;
      if (current == null || current.isAnonymous) {
        _user = null;
        _status = AuthSessionStatus.unauthenticated;
      } else {
        final refreshed = await _repository.reloadAndRefreshIfVerified();
        if (gen != _generation) return;
        _user = refreshed;
        if (refreshed == null || refreshed.isAnonymous) {
          _status = AuthSessionStatus.unauthenticated;
        } else if (!refreshed.emailVerified) {
          _status = AuthSessionStatus.authenticatedUnverified;
        } else {
          // Profile onboarding persistence is scheduled for M06.4.
          _status = AuthSessionStatus.verifiedIncompleteProfile;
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

  void enterGuest() {
    _generation++;
    _user = null;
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
        _status = AuthSessionStatus.verifiedIncompleteProfile;
        _infoMessage = 'Email verified.';
        return true;
      }
      _status = AuthSessionStatus.authenticatedUnverified;
      _infoMessage =
          'Your email is not verified yet. Open the link in your inbox, then check again.';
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

  Future<void> signOut() async {
    _generation++;
    _isBusy = false;
    _user = null;
    _termsAcceptedInSession = false;
    _lastVerificationSentAt = null;
    _errorMessage = null;
    _infoMessage = null;
    _status = AuthSessionStatus.unauthenticated;
    notifyListeners();
    try {
      await _repository.signOut();
    } catch (_) {
      // Local session is already cleared; ignore remote signOut errors.
    }
  }
}
