import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../services/profile_service.dart';
import '../services/service_exception.dart';
import 'load_status.dart';

class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._service);

  final ProfileService _service;
  StreamSubscription<AppUser?>? _subscription;

  String? _uid;
  LoadStatus _status = LoadStatus.loading;
  String? _errorMessage;
  AppUser? _profile;

  LoadStatus get status => _status;
  String? get errorMessage => _errorMessage;
  AppUser? get profile => _profile;

  void watchUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _subscription?.cancel();
    _subscription = null;
    _profile = null;
    _errorMessage = null;

    if (uid == null) {
      _status = LoadStatus.ready;
      return;
    }

    _status = LoadStatus.loading;
    _subscription = _service.watchProfile(uid).listen(
      (profile) {
        _profile = profile;
        _status = LoadStatus.ready;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        _status = LoadStatus.error;
        _errorMessage = describeError(error);
        notifyListeners();
      },
    );
  }

  void retry() {
    final uid = _uid;
    _uid = null;
    watchUser(uid);
    notifyListeners();
  }

  Future<void> updateFullName(AppUser account, String fullName) {
    final current = _profile;
    return _service.saveProfile(
      AppUser(
        uid: account.uid,
        email: current == null || current.email.isEmpty
            ? account.email
            : current.email,
        fullName: fullName.trim(),
        createdAt: current?.createdAt,
      ),
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
