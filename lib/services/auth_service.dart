import 'package:local_auth/local_auth.dart';

/// Fingerprint / face unlock wrapper. Falls back to the device screen lock.
class AuthService {
  static final _auth = LocalAuthentication();

  static Future<bool> available() async {
    try {
      return await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate([String reason = 'Unlock NotePads Pro']) async {
    try {
      return await _auth.authenticate(localizedReason: reason, persistAcrossBackgrounding: true);
    } catch (_) {
      return false;
    }
  }
}
