import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'api_config.dart';

/// Per-install state: the staff PIN (checked by the server on every request)
/// and a stable device ID, so sales show which phone took them.
///
/// The app is distributed through an unlisted App Store link, so anyone with
/// the link can install it. The PIN is what stops a stranger from using it;
/// the server is the one that enforces it.
class StaffSession extends ChangeNotifier {
  StaffSession._();
  static final StaffSession instance = StaffSession._();

  static const _pinKey = 'staff_pin';
  static const _deviceKey = 'device_id';

  String? _pin;
  String _deviceId = 'unknown-device';

  String? get pin => _pin;
  bool get hasPin => (_pin ?? '').isNotEmpty;
  String get deviceId => _deviceId;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _pin = prefs.getString(_pinKey);

    // A build-time DEVICE_ID still wins (handy for a named test phone).
    if (ApiConfig.deviceIdOverride.isNotEmpty) {
      _deviceId = ApiConfig.deviceIdOverride;
      return;
    }
    var id = prefs.getString(_deviceKey);
    if (id == null || id.isEmpty) {
      id = 'phone-${const Uuid().v4().substring(0, 8)}';
      await prefs.setString(_deviceKey, id);
    }
    _deviceId = id;
  }

  Future<void> savePin(String pin) async {
    _pin = pin;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey, pin);
    notifyListeners();
  }

  /// Sets the PIN used for requests without persisting or notifying, so the
  /// PIN screen can test a candidate PIN against the server first.
  Future<void> savePinQuietly(String? pin) async {
    _pin = pin;
  }

  Future<void> clearPin() async {
    _pin = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinKey);
    notifyListeners();
  }
}
