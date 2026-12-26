import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/connection_service.dart';
import '../services/preferences_service.dart';

class ConnectionProvider extends ChangeNotifier {
  ConnectionProvider(this._service, this._preferences) {
    _loadLastUpdated();
    _subscription = _service.watchOnline().listen(
      _onChanged,
      onError: (Object _) => _onChanged(false),
    );
  }

  static const Duration offlineDelay = Duration(seconds: 3);

  final ConnectionService _service;
  final PreferencesService _preferences;
  late final StreamSubscription<bool> _subscription;

  Timer? _timer;
  bool _online = false;
  bool _isOffline = false;
  bool _disposed = false;
  DateTime? _lastUpdated;

  bool get isOffline => _isOffline;

  DateTime? get lastUpdated => _lastUpdated;

  Future<void> _loadLastUpdated() async {
    final saved = await _preferences.loadLastUpdated();
    if (_disposed || _lastUpdated != null) return;
    _lastUpdated = saved;
    notifyListeners();
  }

  void _onChanged(bool online) {
    if (online || _online) {
      _lastUpdated = DateTime.now();
      _preferences.saveLastUpdated(_lastUpdated!);
    }
    _online = online;
    _timer?.cancel();

    if (!online) {
      _timer = Timer(offlineDelay, () {
        _isOffline = true;
        notifyListeners();
      });
    } else if (_isOffline) {
      _isOffline = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _subscription.cancel();
    super.dispose();
  }
}
