import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

class FirebaseConfigException implements Exception {
  const FirebaseConfigException(this.message, {this.missingKeys = const []});

  final String message;
  final List<String> missingKeys;

  @override
  String toString() => message;
}

class FirebaseEnvironment {
  const FirebaseEnvironment({
    this.live = false,
    this.apiKey = '',
    this.appId = '',
    this.messagingSenderId = '',
    this.projectId = '',
    this.storageBucket = '',
    this.authDomain = '',
    this.gateLat = '',
    this.gateLng = '',
    this.useEmulators = false,
    this.emulatorHost = '',
  });

  factory FirebaseEnvironment.fromEnvironment() => const FirebaseEnvironment(
    live: bool.fromEnvironment('USE_FIREBASE'),
    apiKey: String.fromEnvironment('FIREBASE_API_KEY'),
    appId: String.fromEnvironment('FIREBASE_APP_ID'),
    messagingSenderId: String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
    projectId: String.fromEnvironment('FIREBASE_PROJECT_ID'),
    storageBucket: String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
    authDomain: String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
    gateLat: String.fromEnvironment('GATE_LAT'),
    gateLng: String.fromEnvironment('GATE_LNG'),
    useEmulators: bool.fromEnvironment('USE_FIREBASE_EMULATORS'),
    emulatorHost: String.fromEnvironment('FIREBASE_EMULATOR_HOST'),
  );

  final bool live;
  final String apiKey;
  final String appId;
  final String messagingSenderId;
  final String projectId;
  final String storageBucket;
  final String authDomain;
  final String gateLat;
  final String gateLng;
  final bool useEmulators;
  final String emulatorHost;

  LatLng resolveGate({required LatLng fallbackGate}) {
    if (!live) return fallbackGate;
    final latText = gateLat.trim();
    final lngText = gateLng.trim();
    final missing = <String>[
      if (latText.isEmpty) 'GATE_LAT',
      if (lngText.isEmpty) 'GATE_LNG',
    ];
    if (missing.isNotEmpty) {
      throw FirebaseConfigException(
        '실제 대학 정문 좌표를 설정해 주세요. (누락: ${missing.join(', ')})',
        missingKeys: missing,
      );
    }
    final lat = double.tryParse(latText);
    final lng = double.tryParse(lngText);
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      throw const FirebaseConfigException(
        '실제 대학 정문 좌표 GATE_LAT / GATE_LNG를 확인해 주세요.',
        missingKeys: ['GATE_LAT', 'GATE_LNG'],
      );
    }
    return LatLng(lat, lng);
  }

  FirebaseOptions? resolveOptions() {
    final trimmedApiKey = apiKey.trim();
    final trimmedAppId = appId.trim();
    final trimmedSenderId = messagingSenderId.trim();
    final trimmedProjectId = projectId.trim();
    final trimmedBucket = storageBucket.trim();
    final trimmedDomain = authDomain.trim();
    final hasAnyOption =
        trimmedApiKey.isNotEmpty ||
        trimmedAppId.isNotEmpty ||
        trimmedSenderId.isNotEmpty ||
        trimmedProjectId.isNotEmpty ||
        trimmedBucket.isNotEmpty ||
        trimmedDomain.isNotEmpty;
    if (!hasAnyOption) return null;
    final missing = <String>[
      if (trimmedApiKey.isEmpty) 'FIREBASE_API_KEY',
      if (trimmedAppId.isEmpty) 'FIREBASE_APP_ID',
      if (trimmedSenderId.isEmpty) 'FIREBASE_MESSAGING_SENDER_ID',
      if (trimmedProjectId.isEmpty) 'FIREBASE_PROJECT_ID',
      if (trimmedBucket.isEmpty) 'FIREBASE_STORAGE_BUCKET',
    ];
    if (missing.isNotEmpty) {
      throw FirebaseConfigException(
        'Firebase 앱 설정이 누락되었어요. (누락: ${missing.join(', ')})',
        missingKeys: missing,
      );
    }
    return FirebaseOptions(
      apiKey: trimmedApiKey,
      appId: trimmedAppId,
      messagingSenderId: trimmedSenderId,
      projectId: trimmedProjectId,
      storageBucket: trimmedBucket,
      authDomain: trimmedDomain.isEmpty ? null : trimmedDomain,
    );
  }

  String resolveEmulatorHost({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    final trimmed = emulatorHost.trim();
    if (trimmed.isEmpty) {
      return !isWeb && platform == TargetPlatform.android
          ? '10.0.2.2'
          : '127.0.0.1';
    }
    if (RegExp(r'\s').hasMatch(trimmed) || trimmed.contains('://')) {
      throw const FirebaseConfigException(
        'FIREBASE_EMULATOR_HOST 형식을 확인해 주세요.',
        missingKeys: ['FIREBASE_EMULATOR_HOST'],
      );
    }
    return trimmed;
  }
}
