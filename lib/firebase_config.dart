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

const _key = 'AIzaSyDU9Zw1i-IKeoNvnpHpBBpUwe260l682uA';
const _project = 'lifestreak-ddd98';
const _sender = '463849012545';

const _web = FirebaseOptions(
  apiKey: _key,
  appId: '1:463849012545:web:bf8b2f7e2d7dd70c7535c0',
  messagingSenderId: _sender,
  projectId: _project,
  authDomain: '$_project.firebaseapp.com',
);
const _ios = FirebaseOptions(
  apiKey: _key,
  appId: '1:463849012545:ios:447a1830f6849ee07535c0',
  messagingSenderId: _sender,
  projectId: _project,
  iosBundleId: 'app.lifestreak.my',
);
const _android = FirebaseOptions(
  apiKey: _key,
  appId: '1:463849012545:android:e5070a9659d075757535c0',
  messagingSenderId: _sender,
  projectId: _project,
);
