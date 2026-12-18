import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

import '../models/auth_models.dart';

abstract interface class AuthRepository {
  Stream<AuthUserSnapshot?> authStateChanges();
  AuthUserSnapshot? get currentUser;

  Future<RegistrationResult> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  });

  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail({required String email});

  Future<void> sendVerificationEmail();

  Future<AuthUserSnapshot?> reloadAndRefreshIfVerified();

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth}) : _clientOverride = auth;

  final FirebaseAuth? _clientOverride;
  FirebaseAuth get _client => _clientOverride ?? FirebaseAuth.instance;

  static AuthUserSnapshot? _mapUser(User? user) {
    if (user == null) return null;
    return AuthUserSnapshot(
      uid: user.uid,
      email: user.email,
      displayName: user.displayName,
      emailVerified: user.emailVerified,
      isAnonymous: user.isAnonymous,
    );
  }

  @override
  Stream<AuthUserSnapshot?> authStateChanges() =>
      _client.authStateChanges().map(_mapUser);

  @override
  AuthUserSnapshot? get currentUser => _mapUser(_client.currentUser);

  @override
  Future<RegistrationResult> registerWithEmailAndPassword({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = fullName.trim();
    late final UserCredential credential;
    try {
      credential = await _client.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } on SocketException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('unavailable') ||
          msg.contains('unreachable')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to complete this request. Please try again.',
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('network') || msg.contains('socket')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to create account right now. Please try again.',
      );
    }

    final user = credential.user;
    if (user == null) {
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to complete registration. Please try again.',
      );
    }

    String? warning;
    try {
      await user.updateDisplayName(trimmedName);
    } on FirebaseAuthException {
      warning =
          'Account created, but your profile name could not be updated yet.';
    } catch (_) {
      warning =
          'Account created, but your profile name could not be updated yet.';
    }

    var verificationSent = false;
    try {
      await user.sendEmailVerification();
      verificationSent = true;
    } on FirebaseAuthException catch (e) {
      final mapped = AuthErrorMapper.fromFirebaseCode(e.code);
      warning =
          'Account created, but we could not send the verification email: ${mapped.message}';
    } catch (_) {
      warning =
          'Account created, but we could not send the verification email. Use Resend to try again.';
    }

    final snapshot =
        _mapUser(_client.currentUser) ?? _mapUser(user)!;
    return RegistrationResult(
      user: snapshot,
      verificationEmailSent: verificationSent,
      warningMessage: warning,
    );
  }

  @override
  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _client.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null || user.isAnonymous) {
        throw const AuthFailure(
          AuthExceptionCode.invalidCredentials,
          'Invalid email or password.',
        );
      }
      if (user.emailVerified) {
        await user.getIdToken(true);
      }
      return _mapUser(_client.currentUser) ?? _mapUser(user)!;
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } on SocketException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('unavailable') ||
          msg.contains('unreachable')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to complete this request. Please try again.',
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('network') || msg.contains('socket')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to sign in right now. Please try again.',
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    try {
      await _client.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Avoid disclosing whether an email address is registered.
      if (e.code == 'user-not-found') return;
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } catch (_) {
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to process your request right now. Please try again.',
      );
    }
  }

  @override
  Future<void> sendVerificationEmail() async {
    final user = _client.currentUser;
    if (user == null) {
      throw const AuthFailure(
        AuthExceptionCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } catch (_) {
      throw const AuthFailure(
        AuthExceptionCode.verificationSendFailed,
        'Could not send verification email. Please try again.',
      );
    }
  }

  @override
  Future<AuthUserSnapshot?> reloadAndRefreshIfVerified() async {
    final user = _client.currentUser;
    if (user == null) {
      throw const AuthFailure(
        AuthExceptionCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    try {
      await user.reload();
      final refreshed = _client.currentUser;
      if (refreshed == null) {
        throw const AuthFailure(
          AuthExceptionCode.sessionExpired,
          'Your session has expired. Please sign in again.',
        );
      }
      if (refreshed.emailVerified) {
        await refreshed.getIdToken(true);
      }
      return _mapUser(_client.currentUser);
    } on AuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-disabled' &&
          e.code != 'user-token-expired' &&
          e.code != 'invalid-user-token' &&
          e.code != 'user-not-found') {
        try {
          final net = await Connectivity().checkConnectivity();
          if (net.every((r) => r == ConnectivityResult.none)) {
            throw const AuthFailure(
              AuthExceptionCode.networkRequestFailed,
              'Network unavailable. Check your connection and try again.',
            );
          }
        } on AuthFailure {
          rethrow;
        } catch (_) {}
      }
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } on SocketException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } catch (_) {
      try {
        final net = await Connectivity().checkConnectivity();
        if (net.every((r) => r == ConnectivityResult.none)) {
          throw const AuthFailure(
            AuthExceptionCode.networkRequestFailed,
            'Network unavailable. Check your connection and try again.',
          );
        }
      } on AuthFailure {
        rethrow;
      } catch (_) {}
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to check verification status. Please try again.',
      );
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _client.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw const AuthFailure(
        AuthExceptionCode.sessionExpired,
        'Your session has expired. Please sign in again.',
      );
    }
    try {
      final cred = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } on SocketException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('unavailable') ||
          msg.contains('unreachable')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to complete this request. Please try again.',
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('network') || msg.contains('socket')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to update password right now. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client.signOut();
    } on FirebaseAuthException catch (e) {
      throw AuthErrorMapper.fromFirebaseCode(e.code);
    } on SocketException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on TimeoutException {
      throw const AuthFailure(
        AuthExceptionCode.networkRequestFailed,
        'Network unavailable. Check your connection and try again.',
      );
    } on PlatformException catch (e) {
      final msg = '${e.code} ${e.message ?? ''}'.toLowerCase();
      if (msg.contains('network') ||
          msg.contains('timeout') ||
          msg.contains('unavailable') ||
          msg.contains('unreachable')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to complete this request. Please try again.',
      );
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('network') || msg.contains('socket')) {
        throw const AuthFailure(
          AuthExceptionCode.networkRequestFailed,
          'Network unavailable. Check your connection and try again.',
        );
      }
      throw const AuthFailure(
        AuthExceptionCode.unknown,
        'Unable to sign out right now.',
      );
    }
  }
}
