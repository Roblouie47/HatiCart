import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase_options.dart';

final firebaseBootstrapServiceProvider = Provider<FirebaseBootstrapService>((
  ref,
) {
  return FirebaseBootstrapService();
});

final firebaseBootstrapProvider = FutureProvider<FirebaseBootstrapState>((
  ref,
) async {
  return ref.watch(firebaseBootstrapServiceProvider).initialize();
});

class FirebaseBootstrapState {
  const FirebaseBootstrapState({
    required this.isReady,
    required this.isConfigured,
    required this.message,
  });

  final bool isReady;
  final bool isConfigured;
  final String message;
}

class FirebaseBootstrapService {
  FirebaseBootstrapState? _cachedState;

  Future<FirebaseBootstrapState> initialize() async {
    if (_cachedState != null) {
      return _cachedState!;
    }

    if (!(Platform.isAndroid || Platform.isIOS)) {
      return _cachedState = const FirebaseBootstrapState(
        isReady: false,
        isConfigured: false,
        message: 'Firebase sync is available only on Android and iPhone builds.',
      );
    }

    if (!DefaultFirebaseOptions.isConfigured) {
      return _cachedState = const FirebaseBootstrapState(
        isReady: false,
        isConfigured: false,
        message:
            'Firebase is not configured yet. Add real Firebase options to enable accounts and household sync.',
      );
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }

      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: true,
      );

      return _cachedState = const FirebaseBootstrapState(
        isReady: true,
        isConfigured: true,
        message: 'Firebase sync is ready.',
      );
    } catch (error) {
      return _cachedState = FirebaseBootstrapState(
        isReady: false,
        isConfigured: true,
        message: 'Firebase failed to initialize: $error',
      );
    }
  }
}
