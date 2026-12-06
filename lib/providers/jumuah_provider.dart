import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/jumuah_info.dart';
import '../services/masjid_service.dart';
import '../services/service_exception.dart';
import 'load_status.dart';

/// This week's Jumu'ah details, shared by Home (S1) and Jumu'ah (S4).
class JumuahProvider extends ChangeNotifier {
  JumuahProvider(this._service) {
    _listen();
  }

  final MasjidService _service;
  StreamSubscription<JumuahInfo?>? _subscription;

  LoadStatus _status = LoadStatus.loading;
  String? _errorMessage;
  JumuahInfo? _info;

  LoadStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// Null when the masjid has not published Jumu'ah details yet.
  JumuahInfo? get info => _info;

  void _listen() {
    _subscription?.cancel();
    _subscription = _service.watchJumuah().listen(
      (info) {
        _info = info;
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

  /// Tries loading again after an error.
  void retry() {
    _status = LoadStatus.loading;
    _errorMessage = null;
    notifyListeners();
    _listen();
  }

  Future<void> save(JumuahInfo info) => _service.saveJumuah(info);

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
