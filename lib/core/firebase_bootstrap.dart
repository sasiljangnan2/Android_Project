import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import 'config.dart';
import 'firebase_config.dart';

Future<void> initializeFirebase({FirebaseEnvironment? environment}) async {
  final env = environment ?? FirebaseEnvironment.fromEnvironment();
  env.resolveGate(fallbackGate: AppConfig.demoGate);
  final options = env.resolveOptions();
  if (Firebase.apps.isEmpty) {
    if (options != null) {
      await Firebase.initializeApp(options: options);
    } else {
      await Firebase.initializeApp();
    }
  }
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: false,
  );
  if (env.useEmulators) {
    final host = env.resolveEmulatorHost(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
    );
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFunctions.instanceFor(region: 'asia-northeast3')
        .useFunctionsEmulator(host, 5001);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    await FirebaseStorage.instance.useStorageEmulator(host, 9199);
  }
  // Restore persisted Firebase Auth session before the first frame renders.
  await FirebaseAuth.instance.authStateChanges().first.timeout(
    const Duration(seconds: 5),
    onTimeout: () => FirebaseAuth.instance.currentUser,
  );
}
