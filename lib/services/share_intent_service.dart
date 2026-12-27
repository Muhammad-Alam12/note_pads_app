import 'package:flutter/services.dart';

/// Talks to the Android side: text shared from other apps, home-screen
/// widget buttons, and pushing fresh data to the widget.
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

  /// Widget button that launched the app: note | list | voice | expense | open.
  static Future<String?> initialAction() async {
    try {
      return await _ch.invokeMethod<String>('getAction');
    } catch (_) {
      return null;
    }
  }

  /// Called when text is shared or a widget button is tapped while open.
  static void listen(void Function(String text) onText, {void Function(String action)? onAction}) {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'onShared' && call.arguments is String) onText(call.arguments as String);
      if (call.method == 'onAction' && call.arguments is String) onAction?.call(call.arguments as String);
    });
  }

  static Future<void> updateWidget(Map<String, String> data) async {
    try {
      await _ch.invokeMethod('updateWidget', data);
    } catch (_) {}
  }
}
