import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/auth_service.dart';

/// The signed-in admin, shared by Home (admin icon), S5, S6, S7, S8 and S9.
///
/// The sign-in methods throw a [ServiceException] with a readable message
/// ("Incorrect email or password.") that the screen shows to the user.
class AuthProvider extends ChangeNotifier {
  AuthProvider(this._service) {
    _user = _service.currentUser;
    _subscription = _service.userChanges().listen(
      (user) {
        _user = user;
        _checkingSession = false;
        notifyListeners();
      },
      onError: (Object _) {
        _checkingSession = false;
        notifyListeners();
      },
    );
  }

  final AuthService _service;
  late final StreamSubscription<AppUser?> _subscription;

  AppUser? _user;
  bool _checkingSession = true;

  AppUser? get user => _user;
  bool get isSignedIn => _user != null;

  /// True until Firebase has said whether a session was restored.
  bool get isCheckingSession => _checkingSession && _user == null;

  Future<void> signIn({required String email, required String password}) async {
    _user = await _service.signIn(email: email, password: password);
    notifyListeners();
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _user = await _service.signUp(
      fullName: fullName,
      email: email,
      password: password,
    );
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) =>
      _service.sendPasswordReset(email);

  Future<void> signOut() async {
    await _service.signOut();
    _user = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
