// Firebase options for project notepad1-dd1ea (generated from
// android/app/google-services.json, same as `flutterfire configure`).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Firebase is not configured for web.');
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('Firebase is only configured for Android.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyD7JYVkoo7bXdaJiXArNN5QBaOlqdoHlo0',
    appId: '1:362261068460:android:273e72b810b9d08daabd09',
    messagingSenderId: '362261068460',
    projectId: 'notepad1-dd1ea',
    storageBucket: 'notepad1-dd1ea.firebasestorage.app',
  );
}
