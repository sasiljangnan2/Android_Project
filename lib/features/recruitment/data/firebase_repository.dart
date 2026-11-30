import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:latlong2/latlong.dart';

import '../domain/recruitment.dart';
import 'repository.dart';

String detectImageContentType(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return 'image/png';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return 'image/jpeg';
  }
  if (bytes.length >= 6 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38 &&
      (bytes[4] == 0x37 || bytes[4] == 0x39) &&
      bytes[5] == 0x61) {
    return 'image/gif';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x45 &&
      bytes[10] == 0x42 &&
      bytes[11] == 0x50) {
    return 'image/webp';
  }
  return 'image/jpeg';
}

class FirebaseRepository implements RecruitmentRepository {
  FirebaseRepository({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    FirebaseStorage? storage,
  }) : _auth = auth,
       _functions = functions,
       _storage = storage;

  final FirebaseAuth? _auth;
  final FirebaseFunctions? _functions;
  final FirebaseStorage? _storage;

  FirebaseAuth get _authClient => _auth ?? FirebaseAuth.instance;
  FirebaseFunctions get _functionsClient =>
      _functions ?? FirebaseFunctions.instanceFor(region: 'asia-northeast3');
  FirebaseStorage get _storageClient => _storage ?? FirebaseStorage.instance;

  @override
  bool get isDemo => false;
  @override
  String? get email => _authClient.currentUser?.email;
  @override
  Stream<String?> get authChanges =>
      _authClient.authStateChanges().map((u) => u?.uid);
  @override
  String? get uid => _authClient.currentUser?.uid;
  Future<dynamic> _call(String name, Map<String, dynamic> data) async =>
      (await _functionsClient
              .httpsCallable(
                name,
                options: HttpsCallableOptions(
                  timeout: const Duration(seconds: 5),
                ),
              )
              .call<dynamic>(data))
          .data;
  Recruitment _parse(dynamic j) =>
      Recruitment.fromJson(Map<String, dynamic>.from(j as Map));
  @override
  Future<void> signIn(
    String email,
    String password, {
    bool register = false,
  }) async {
    final normalized = email.trim();
    if (register) {
      await _authClient.createUserWithEmailAndPassword(
        email: normalized,
        password: password,
      );
    } else {
      await _authClient.signInWithEmailAndPassword(
        email: normalized,
        password: password,
      );
    }
  }

  @override
  Future<void> signOut() => _authClient.signOut();
  @override
  Future<List<Recruitment>> list(LatLng center, int radius) async =>
      (await _call('listRecruitments', {
        'lat': center.latitude,
        'lng': center.longitude,
        'radius': radius,
      }) as List).map(_parse).toList();
  @override
  Future<Recruitment> get(String id) async =>
      _parse(await _call('getRecruitment', {'id': id}));
  @override
  Future<Recruitment> create(
    String requestId,
    Map<String, dynamic> data,
  ) async => _parse(
    await _call('createRecruitment', {...data, 'requestId': requestId}),
  );
  @override
  Future<Recruitment> participate(String id, {bool cancel = false}) async =>
      _parse(
        await _call(cancel ? 'cancelParticipation' : 'joinRecruitment', {
          'id': id,
        }),
      );
  @override
  Future<String> upload(String requestId, Uint8List bytes) async {
    final currentUid = uid;
    if (currentUid == null) throw StateError('로그인이 필요해요.');
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw StateError('사진은 5MB 이하로 선택해 주세요.');
    }
    final path = 'recruitmentPhotos/$currentUid/$requestId';
    final ref = _storageClient.ref(path);
    try {
      await ref.getMetadata().timeout(const Duration(seconds: 5));
      return path;
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
    await ref
        .putData(
          bytes,
          SettableMetadata(contentType: detectImageContentType(bytes)),
        )
        .timeout(const Duration(seconds: 5));
    return path;
  }

  @override
  Future<Uint8List?> photo(String path) async {
    if (path.trim().isEmpty) return null;
    return _storageClient
        .ref(path)
        .getData(5 * 1024 * 1024)
        .timeout(const Duration(seconds: 5));
  }

  @override
  Future<List<ChatMessage>> messages(
    String id, {
    ChatMessage? before,
    DateTime? since,
    int limit = 100,
  }) async =>
      (await _call('listMessages', {
            'id': id,
            'limit': limit,
            if (since != null) 'since': since.toUtc().toIso8601String(),
            if (before != null)
              'before': {
                'at': before.at.toUtc().toIso8601String(),
                'id': before.id,
              },
          }) as List)
          .map((dynamic raw) {
            final m = Map<String, dynamic>.from(raw as Map);
            return ChatMessage(
              m['uid'] as String,
              m['text'] as String,
              DateTime.parse(m['at'] as String),
              id: m['id'] as String? ?? '',
            );
          })
          .toList();
  @override
  Future<void> send(String id, String requestId, String text) async {
    await _call('sendMessage', {
      'id': id,
      'requestId': requestId,
      'text': text,
    });
  }
}
