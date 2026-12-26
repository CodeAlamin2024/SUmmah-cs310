import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';
import 'firestore_guard.dart';
import 'service_exception.dart';

/// Sign-in, sign-up and sign-out for masjid admins (S5, S6, S7).
abstract class AuthService {
  /// The signed-in admin, or null. Emits on sign-in, sign-out and profile
  /// changes; Firebase keeps the session, so an admin who reopens the app
  /// is still signed in.
  Stream<AppUser?> userChanges();

  AppUser? get currentUser;

  Future<AppUser> signIn({required String email, required String password});

  /// Creates the account, saves the name and stores the profile at
  /// `users/{uid}`. The new admin is signed in afterwards.
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);
}

/// [AuthService] backed by Firebase Authentication (email and password).
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  static const Duration _timeout = Duration(seconds: 20);

  @override
  Stream<AppUser?> userChanges() => _auth.userChanges().map(_toAppUser);

  @override
  AppUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Future<AppUser> signIn({required String email, required String password}) {
    return _guard(() async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _requireUser(credential.user);
    });
  }

  @override
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final user = await _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final created = credential.user;
      if (created == null) throw const ServiceException(_genericMessage);
      await created.updateDisplayName(fullName.trim());
      return created;
    });

    final appUser = AppUser(
      uid: user.uid,
      email: user.email ?? email.trim(),
      fullName: fullName.trim(),
    );

    // The profile document belongs to this user only (see firestore.rules).
    try {
      await FirestoreGuard.run(
        () => _firestore.collection('users').doc(user.uid).set({
          ...appUser.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        }),
      );
    } on WriteQueuedException {
      return appUser;
    } on ServiceException catch (error) {
      throw ServiceException(
        'Your account was created, but your profile could not be saved. '
        '${error.message}',
      );
    }
    return appUser;
  }

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  @override
  Future<void> sendPasswordReset(String email) {
    return _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  static AppUser? _toAppUser(User? user) {
    if (user == null) return null;
    return AppUser(
      uid: user.uid,
      email: user.email ?? '',
      fullName: user.displayName,
    );
  }

  static AppUser _requireUser(User? user) {
    final appUser = _toAppUser(user);
    if (appUser == null) throw const ServiceException(_genericMessage);
    return appUser;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on FirebaseAuthException catch (error) {
      throw ServiceException(messageFor(error.code));
    } on TimeoutException {
      throw const ServiceException(
        'Signing in is taking too long. Check your internet connection and try again.',
      );
    }
  }

  static const String _genericMessage =
      'Something went wrong. Please try again.';

  /// Clear messages for the common Firebase Authentication error codes.
  static String messageFor(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'missing-email':
        return 'Enter your email address first.';
      case 'user-disabled':
        return 'This account has been disabled. Contact the masjid committee.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for this email. Sign in instead.';
      case 'weak-password':
        return 'That password is too weak. Use at least 8 characters, '
            'with letters and numbers.';
      case 'operation-not-allowed':
      case 'configuration-not-found':
        return 'Email sign-in is not enabled for this Firebase project yet. '
            'Turn on Email/Password in Firebase console → Authentication.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      default:
        return 'Something went wrong ($code). Please try again.';
    }
  }
}
