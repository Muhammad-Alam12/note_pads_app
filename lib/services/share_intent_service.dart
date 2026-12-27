import 'package:flutter/services.dart';

/// Receives text shared to the app from WhatsApp, Chrome, etc.
class ShareIntentService {
  static const _ch = MethodChannel('notepads/share');

  /// Text the app was launched with (if any). Cleared after reading.
  static Future<String?> initial() async {
    try {
      return await _ch.invokeMethod<String>('getSharedText');
    } catch (_) {
      return null;
    }
  }

  /// Called when text is shared while the app is already open.
  static void listen(void Function(String text) onText) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onShared' && call.arguments is String) onText(call.arguments as String);
    });
  }
}
