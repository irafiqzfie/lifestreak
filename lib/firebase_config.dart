import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Set to use the Firebase emulator on this computer instead of the real one.
const useEmulator = bool.fromEnvironment('EMULATOR');

/// Says which Firebase project the app belongs to. These values are made to be
/// public: firestore.rules decides who can see what.
///
/// Null for a platform that isn't registered with Firebase yet. The app then
/// works without accounts.
FirebaseOptions? get firebaseOptions {
  if (useEmulator) {
    return const FirebaseOptions(
      apiKey: 'demo',
      appId: '1:1:web:1',
      messagingSenderId: '1',
      projectId: 'demo-lifestreak',
    );
  }
  if (kIsWeb) return _web;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => _ios,
    TargetPlatform.android => _android,
    _ => null,
  };
}

const FirebaseOptions? _web = null;
const FirebaseOptions? _ios = null;
const FirebaseOptions? _android = null;
