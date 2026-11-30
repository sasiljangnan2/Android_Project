import 'dart:async';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hungry_student/core/config.dart';
import 'package:hungry_student/core/errors.dart';
import 'package:hungry_student/core/firebase_config.dart';
import 'package:hungry_student/features/recruitment/data/firebase_repository.dart';
import 'package:hungry_student/features/recruitment/data/repository.dart';
import 'package:hungry_student/features/recruitment/domain/recruitment.dart';
import 'package:hungry_student/main.dart';
import 'package:latlong2/latlong.dart';

class _PersistedLiveRepository implements RecruitmentRepository {
  _PersistedLiveRepository({String? initialUid, String? initialEmail})
    : _uid = initialUid,
      _email = initialEmail;

  final _auth = StreamController<String?>.broadcast();
  String? _uid;
  String? _email;

  void emitSession(String? uid, String? email) {
    _uid = uid;
    _email = email;
    _auth.add(uid);
  }

  @override
  bool get isDemo => false;
  @override
  String? get uid => _uid;
  @override
  String? get email => _email;
  @override
  Stream<String?> get authChanges => _auth.stream;
  @override
  Future<void> signIn(
    String email,
    String password, {
    bool register = false,
  }) async {
    emitSession('live-uid-1', email.trim());
  }

  @override
  Future<void> signOut() async {
    emitSession(null, null);
  }

  @override
  Future<List<Recruitment>> list(LatLng center, int radius) async => [];
  @override
  Future<Recruitment> get(String id) async =>
      throw StateError('모집을 찾을 수 없어요.');
  @override
  Future<Recruitment> create(
    String requestId,
    Map<String, dynamic> data,
  ) async => throw UnimplementedError();
  @override
  Future<Recruitment> participate(String id, {bool cancel = false}) async =>
      throw UnimplementedError();
  @override
  Future<String> upload(String requestId, Uint8List bytes) async =>
      throw UnimplementedError();
  @override
  Future<Uint8List?> photo(String path) async => null;
  @override
  Future<List<ChatMessage>> messages(
    String id, {
    ChatMessage? before,
    DateTime? since,
    int limit = 100,
  }) async => [];
  @override
  Future<void> send(String id, String requestId, String text) async {}

  Future<void> dispose() => _auth.close();
}

void main() {
  test('FirebaseEnvironment는 실제 모드 좌표와 부분 설정 누락을 차단한다', () {
    const demoEnv = FirebaseEnvironment(live: false);
    expect(
      demoEnv.resolveGate(fallbackGate: AppConfig.demoGate),
      AppConfig.demoGate,
    );

    const missingGate = FirebaseEnvironment(live: true);
    expect(
      () => missingGate.resolveGate(fallbackGate: AppConfig.demoGate),
      throwsA(
        isA<FirebaseConfigException>().having(
          (e) => e.missingKeys,
          'missingKeys',
          ['GATE_LAT', 'GATE_LNG'],
        ),
      ),
    );

    const invalidGate = FirebaseEnvironment(
      live: true,
      gateLat: '91',
      gateLng: '127.01',
    );
    expect(
      () => invalidGate.resolveGate(fallbackGate: AppConfig.demoGate),
      throwsA(isA<FirebaseConfigException>()),
    );

    const validGate = FirebaseEnvironment(
      live: true,
      gateLat: ' 37.58323278825486 ',
      gateLng: ' 127.01038751364028 ',
    );
    final resolvedGate = validGate.resolveGate(
      fallbackGate: AppConfig.demoGate,
    );
    expect(resolvedGate.latitude, closeTo(37.58323278825486, 1e-9));
    expect(resolvedGate.longitude, closeTo(127.01038751364028, 1e-9));

    const emptyOptions = FirebaseEnvironment(live: true);
    expect(emptyOptions.resolveOptions(), isNull);

    const partialOptions = FirebaseEnvironment(
      live: true,
      projectId: 'my-project',
    );
    expect(
      partialOptions.resolveOptions,
      throwsA(
        isA<FirebaseConfigException>()
            .having((e) => e.missingKeys, 'missingKeys', [
              'FIREBASE_API_KEY',
              'FIREBASE_APP_ID',
              'FIREBASE_MESSAGING_SENDER_ID',
              'FIREBASE_STORAGE_BUCKET',
            ])
            .having((e) => e.message, 'message', isNot(contains('my-project'))),
      ),
    );

    const fullOptions = FirebaseEnvironment(
      live: true,
      apiKey: ' key-1 ',
      appId: ' app-1 ',
      messagingSenderId: ' 12345 ',
      projectId: ' proj-1 ',
      storageBucket: ' proj-1.firebasestorage.app ',
      authDomain: '   ',
    );
    final options = fullOptions.resolveOptions();
    expect(options, isNotNull);
    expect(options!.apiKey, 'key-1');
    expect(options.projectId, 'proj-1');
    expect(options.storageBucket, 'proj-1.firebasestorage.app');
    expect(options.authDomain, isNull);
  });

  test('FirebaseEnvironment는 에뮬레이터 호스트 기본값과 형식을 검증한다', () {
    const defaults = FirebaseEnvironment(live: true, useEmulators: true);
    expect(
      defaults.resolveEmulatorHost(
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      '10.0.2.2',
    );
    expect(
      defaults.resolveEmulatorHost(
        isWeb: true,
        platform: TargetPlatform.android,
      ),
      '127.0.0.1',
    );
    expect(
      defaults.resolveEmulatorHost(isWeb: false, platform: TargetPlatform.iOS),
      '127.0.0.1',
    );

    const custom = FirebaseEnvironment(
      live: true,
      useEmulators: true,
      emulatorHost: ' 192.168.0.10 ',
    );
    expect(
      custom.resolveEmulatorHost(
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      '192.168.0.10',
    );

    const invalid = FirebaseEnvironment(
      live: true,
      useEmulators: true,
      emulatorHost: 'http://127.0.0.1',
    );
    expect(
      () => invalid.resolveEmulatorHost(
        isWeb: false,
        platform: TargetPlatform.android,
      ),
      throwsA(isA<FirebaseConfigException>()),
    );
  });

  test('이미지 콘텐츠 타입 감지와 Callable JSON 숫자 파싱을 처리한다', () {
    expect(
      detectImageContentType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
      'image/jpeg',
    );
    expect(
      detectImageContentType(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
      ),
      'image/png',
    );
    expect(
      detectImageContentType(
        Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61]),
      ),
      'image/gif',
    );
    expect(
      detectImageContentType(
        Uint8List.fromList([
          0x52,
          0x49,
          0x46,
          0x46,
          0x00,
          0x00,
          0x00,
          0x00,
          0x57,
          0x45,
          0x42,
          0x50,
        ]),
      ),
      'image/webp',
    );
    expect(detectImageContentType(Uint8List.fromList([1, 2, 3])), 'image/jpeg');

    final item = Recruitment.fromJson({
      'id': 'u1_req1',
      'product': '달걀 30구',
      'quantity': '30구',
      'price': 9900.0,
      'estimate': 3300.0,
      'target': 3.0,
      'ownerId': 'u1',
      'members': ['u1'],
      'deadline': '2026-12-31T12:00:00.000Z',
      'place': '정문 앞',
      'lat': 37.5832,
      'lng': 127.0103,
      'photo': 'recruitmentPhotos/u1/req1',
      'status': 'open',
    });
    expect(item.price, 9900);
    expect(item.estimate, 3300);
    expect(item.target, 3);
  });

  test('Storage FirebaseException은 명확한 안내와 확정 거절로 구분된다', () {
    final denied = FirebaseException(
      plugin: 'firebase_storage',
      code: 'unauthorized',
    );
    expect(friendlyError(denied), contains('5MB'));
    expect(isDefiniteRejection(denied), isTrue);

    final retryExceeded = FirebaseException(
      plugin: 'firebase_storage',
      code: 'retry-limit-exceeded',
    );
    expect(friendlyError(retryExceeded), contains('시간이 초과'));
    expect(isDefiniteRejection(retryExceeded), isFalse);

    const configError = FirebaseConfigException('설정 누락');
    expect(friendlyError(configError), '설정 누락');
    expect(isDefiniteRejection(configError), isTrue);
  });

  testWidgets('복원된 Firebase 세션으로 바로 진입하고 로그아웃 시 로그인 화면으로 돌아간다', (
    tester,
  ) async {
    final repository = _PersistedLiveRepository(
      initialUid: 'persisted-user',
      initialEmail: 'student@hansung.ac.kr',
    );
    addTearDown(repository.dispose);

    await tester.pumpWidget(HungryStudentApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('주변 모집'), findsOneWidget);
    expect(find.byKey(const Key('demo-login')), findsNothing);

    await repository.signOut();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('auth-submit')), findsOneWidget);
    expect(find.byKey(const Key('demo-login')), findsNothing);
  });
}
