import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  const DefaultFirebaseOptions._();

  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static bool get isConfigured {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return _isValid(android.apiKey) &&
            _isValid(android.appId) &&
            _isValid(android.projectId);
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return _isValid(ios.apiKey) &&
            _isValid(ios.appId) &&
            _isValid(ios.projectId) &&
            _isValid(ios.iosBundleId ?? '');
      default:
        return false;
    }
  }

  static bool _isValid(String value) {
    return value.isNotEmpty && !value.startsWith('YOUR_');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'YOUR_ANDROID_FIREBASE_API_KEY_HERE',
    appId: 'YOUR_ANDROID_FIREBASE_APP_ID_HERE',
    messagingSenderId: 'YOUR_FIREBASE_MESSAGING_SENDER_ID_HERE',
    projectId: 'YOUR_FIREBASE_PROJECT_ID_HERE',
    storageBucket: 'YOUR_FIREBASE_STORAGE_BUCKET_HERE',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'YOUR_IOS_FIREBASE_API_KEY_HERE',
    appId: 'YOUR_IOS_FIREBASE_APP_ID_HERE',
    messagingSenderId: 'YOUR_FIREBASE_MESSAGING_SENDER_ID_HERE',
    projectId: 'YOUR_FIREBASE_PROJECT_ID_HERE',
    storageBucket: 'YOUR_FIREBASE_STORAGE_BUCKET_HERE',
    iosClientId: 'YOUR_IOS_FIREBASE_CLIENT_ID_HERE',
    iosBundleId: 'com.haticart.hatiCart',
  );
}
