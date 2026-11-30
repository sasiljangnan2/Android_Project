import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:hungry_student/core/network_monitor.dart';
import 'package:hungry_student/core/errors.dart';
import 'package:hungry_student/core/theme.dart';
import 'package:hungry_student/features/recruitment/data/file_pending_store.dart';
import 'package:hungry_student/features/recruitment/data/pending_store.dart';
import 'package:hungry_student/features/recruitment/data/recruitment_outbox.dart';
import 'package:hungry_student/features/recruitment/data/repository.dart';
import 'package:hungry_student/features/recruitment/domain/pending_recruitment.dart';
import 'package:hungry_student/features/recruitment/domain/recruitment.dart';
import 'package:hungry_student/features/recruitment/presentation/home_screen.dart';
import 'package:hungry_student/features/recruitment/presentation/outbox_panel.dart';
import 'package:latlong2/latlong.dart';

class TestPhotoPicker extends ImagePickerPlatform {
  TestPhotoPicker(this.bytes);
  final Uint8List bytes;
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => XFile.fromData(bytes, name: 'eggs.png', mimeType: 'image/png');
}

class TestNetwork implements NetworkMonitor {
  bool online = false;
  final events = StreamController<bool>.broadcast(sync: true);
  @override
  Future<bool> get available async => online;
  @override
  Stream<bool> get changes => events.stream;
  void change(bool connected) {
    online = connected;
    events.add(connected);
  }
}

class TestRepository implements RecruitmentRepository {
  String? currentUid = 'account-a';
  int lookups = 0, uploads = 0, creates = 0;
  Object? lookupError, uploadError, createError;
  Completer<void>? lookupGate;
  bool loseResponse = false;
  final records = <String, Recruitment>{};
  final receivedIds = <String>[];
  Uint8List? receivedPhoto;
  @override
  String? get uid => currentUid;
  @override
  String get email => 'offline-test@example.com';
  @override
  bool get isDemo => false;
  @override
  Future<Recruitment> get(String id) async {
    lookups++;
    if (lookupGate != null) await lookupGate!.future;
    if (lookupError != null) throw lookupError!;
    if (records[id] == null) {
      throw FirebaseFunctionsException(
        code: 'not-found',
        message: 'test failure',
      );
    }
    return records[id]!;
  }

  @override
  Future<String> upload(String requestId, Uint8List bytes) async {
    uploads++;
    if (uploadError != null) throw uploadError!;
    receivedPhoto = bytes;
    return 'recruitmentPhotos/$uid/$requestId';
  }

  @override
  Future<Recruitment> create(
    String requestId,
    Map<String, dynamic> data,
  ) async {
    creates++;
    receivedIds.add(requestId);
    if (createError != null) throw createError!;
    final id = '${uid}_$requestId';
    final result = records.putIfAbsent(
      id,
      () => Recruitment.fromJson({
        ...data,
        'id': id,
        'ownerId': uid,
        'members': [uid],
        'status': 'open',
      }),
    );
    if (loseResponse) throw TimeoutException('response lost');
    return result;
  }

  @override
  Future<List<Recruitment>> list(LatLng center, int radius) async =>
      throw FirebaseFunctionsException(
        code: 'unavailable',
        message: 'test failure',
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FailingStore implements PendingRecruitmentStore {
  FailingStore(this.inner);
  final PendingRecruitmentStore inner;
  bool failWrite = false, failDelete = false;
  @override
  Future<List<PendingRecruitment>> read(String uid) => inner.read(uid);
  @override
  Future<void> write(PendingRecruitment request) async {
    if (failWrite) throw const FileSystemException('disk full');
    await inner.write(request);
  }

  @override
  Future<void> delete(PendingRecruitment request) async {
    if (failDelete) throw const FileSystemException('locked');
    await inner.delete(request);
  }
}

class RefreshDuringCreateRepository extends TestRepository {
  Completer<List<Recruitment>>? blockedRefresh;
  int listCalls = 0;

  @override
  Future<List<Recruitment>> list(LatLng center, int radius) async {
    listCalls++;
    final pending = blockedRefresh;
    return pending == null ? records.values.toList() : pending.future;
  }

  @override
  Future<Uint8List?> photo(String path) async => null;
}

void main() {
  late Directory directory;
  late FilePendingRecruitmentStore store;
  late TestRepository repository;
  late TestNetwork network;
  late DateTime now;
  final boxes = <RecruitmentOutbox>[];

  Map<String, dynamic> draft() => {
    'product': '오프라인 달걀',
    'quantity': '30구',
    'price': 9900,
    'estimate': 3300,
    'target': 3,
    'place': '한성대학교 정문',
    'lat': 37.58323278825486,
    'lng': 127.01038751364028,
    'deadline': now.add(const Duration(hours: 1)).toUtc().toIso8601String(),
  };
  RecruitmentOutbox box({PendingRecruitmentStore? storage, String? uid}) {
    final result = RecruitmentOutbox(
      repository: repository,
      store: storage ?? store,
      network: network,
      uid: uid ?? repository.uid!,
      now: () => now,
      pollInterval: const Duration(hours: 1),
    );
    boxes.add(result);
    return result;
  }

  Future<PendingRecruitment> enqueue(
    RecruitmentOutbox outbox, {
    String id = 'stable-id',
  }) => outbox.enqueue(
    requestId: id,
    data: draft(),
    photo: Uint8List.fromList([1, 2, 3, 4]),
  );
  Future<void> connect(RecruitmentOutbox outbox) async {
    network.online = true;
    await outbox.refreshConnection();
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('hungry-outbox-test-');
    store = FilePendingRecruitmentStore(() async => directory);
    repository = TestRepository();
    network = TestNetwork();
    now = DateTime.utc(2026, 11, 30, 12);
  });
  tearDown(() async {
    for (final outbox in boxes) {
      outbox.dispose();
    }
    boxes.clear();
    await network.events.close();
    // The target is the unique test directory returned by createTemp above.
    expect(
      directory.absolute.path.startsWith(Directory.systemTemp.absolute.path),
      isTrue,
    );
    await directory.delete(recursive: true);
  });

  test('오프라인 저장 → 프로세스 복원 → 복구 이벤트로 사진과 같은 ID를 한 번 전송', () async {
    final first = box();
    await first.start();
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final data = draft();
    await first.enqueue(requestId: 'persistent-id', data: data, photo: bytes);
    bytes[0] = 99;
    data['product'] = '수정된 값';
    expect(repository.lookups + repository.uploads + repository.creates, 0);
    first.setActive(false);
    final restored = box();
    await restored.start();
    expect(restored.requests.single.requestId, 'persistent-id');
    expect(restored.requests.single.product, '오프라인 달걀');
    final completed = restored.completed.first;
    network.change(true);
    expect((await completed).id, 'account-a_persistent-id');
    expect(repository.receivedPhoto, [1, 2, 3, 4]);
    expect(repository.receivedIds, ['persistent-id']);
    expect(await store.read('account-a'), isEmpty);
    expect(restored.requests, isEmpty);
  });

  test('서버 저장 후 응답 유실은 재시작 뒤 재조회하여 중복 등록하지 않음', () async {
    final first = box();
    await first.start();
    await enqueue(first);
    repository.loseResponse = true;
    await connect(first);
    expect(first.requests, hasLength(1));
    expect(repository.records, hasLength(1));
    first.setActive(false);
    final restored = box();
    // The stored result is still found even after the original deadline passes.
    now = now.add(const Duration(hours: 2));
    await restored.start();
    expect(restored.requests, isEmpty);
    expect(repository.creates, 1);
    expect(repository.uploads, 1);
  });

  test('여러 복구·수동 요청이 겹쳐도 실행 중 전송은 하나', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.lookupGate = Completer<void>();
    network.change(true);
    final a = outbox.flush(force: true);
    final b = outbox.flush(force: true);
    repository.lookupGate!.complete();
    await Future.wait([a, b]);
    await Future<void>.delayed(Duration.zero);
    expect(repository.creates, 1);
    expect(repository.records, hasLength(1));
  });

  test('일시적인 함수 오류는 대기 유지·백오프 후 같은 ID로 재시도', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.lookupError = FirebaseFunctionsException(
      code: 'unavailable',
      message: 'test failure',
    );
    await connect(outbox);
    await outbox.flush();
    expect(repository.lookups, 1);
    expect(outbox.requests.single.state, PendingRecruitmentState.waiting);
    now = now.add(const Duration(seconds: 5));
    repository.lookupError = null;
    await outbox.flush();
    expect(repository.receivedIds, ['stable-id']);
    expect(outbox.requests, isEmpty);
  });

  test('만료된 미등록 요청은 자동으로 날짜를 바꾸지 않고 확인 상태로 보관', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    now = now.add(const Duration(hours: 2));
    await connect(outbox);
    expect(repository.uploads + repository.creates, 0);
    expect(outbox.requests.single.canDiscard, isTrue);
    expect(
      outbox.requests.single.state,
      PendingRecruitmentState.needsAttention,
    );
    await outbox.flush(force: true);
    expect(repository.lookups, 1);
    final restored = box();
    outbox.setActive(false);
    await restored.start();
    expect(
      restored.requests.single.state,
      PendingRecruitmentState.needsAttention,
    );
    await restored.discard('stable-id');
    expect(await store.read('account-a'), isEmpty);
  });

  test('서버의 명확한 입력 거부를 성공 처리하거나 자동 반복하지 않음', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.createError = FirebaseFunctionsException(
      code: 'invalid-argument',
      message: '제품을 확인하세요.',
    );
    await connect(outbox);
    expect(outbox.requests.single.message, '제품을 확인하세요.');
    await outbox.flush(force: true);
    expect(repository.creates, 1);
    repository.createError = null;
    await outbox.retry('stable-id');
    expect(repository.receivedIds, ['stable-id', 'stable-id']);
    expect(outbox.requests, isEmpty);
  });

  test('인증 오류로 결과를 모르면 요청 삭제를 허용하지 않음', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.lookupError = FirebaseFunctionsException(
      code: 'unauthenticated',
      message: 'test failure',
    );
    await connect(outbox);
    expect(outbox.requests.single.canDiscard, isFalse);
    await expectLater(outbox.discard('stable-id'), throwsStateError);
    expect(await store.read('account-a'), hasLength(1));
  });

  test('조회 중 로그아웃·다른 계정 전환 시 사진 업로드와 생성 차단', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.lookupGate = Completer<void>();
    final flushing = connect(outbox);
    await Future<void>.delayed(Duration.zero);
    repository.currentUid = 'account-b';
    repository.lookupGate!.complete();
    await flushing;
    expect(repository.uploads + repository.creates, 0);
    final otherAccount = box();
    await otherAccount.start();
    expect(otherAccount.requests, isEmpty);
    expect(await store.read('account-a'), hasLength(1));
  });

  test('초기 디스크 저장 실패는 네트워크 전송과 대기 성공 표시를 차단', () async {
    final failing = FailingStore(store)..failWrite = true;
    final outbox = box(storage: failing);
    await outbox.start();
    network.online = true;
    await expectLater(enqueue(outbox), throwsA(isA<FileSystemException>()));
    expect(outbox.requests, isEmpty);
    expect(repository.lookups + repository.uploads + repository.creates, 0);
  });

  test('서버 성공 후 로컬 삭제 실패도 재조회로 복구하고 재생성하지 않음', () async {
    final failing = FailingStore(store)..failDelete = true;
    final outbox = box(storage: failing);
    await outbox.start();
    await enqueue(outbox);
    await connect(outbox);
    expect(outbox.requests, hasLength(1));
    failing.failDelete = false;
    await outbox.flush(force: true);
    expect(outbox.requests, isEmpty);
    expect(repository.creates, 1);
  });

  test('앱이 비활성이면 복구되어도 보내지 않고 재개 시 전송', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    outbox.setActive(false);
    network.change(true);
    await outbox.flush(force: true);
    expect(repository.lookups, 0);
    final completed = outbox.completed.first;
    outbox.setActive(true);
    await completed;
    expect(repository.creates, 1);
  });

  test('불완전 임시 파일은 무시하고 손상된 확정 파일은 보존·보고', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    final files = await directory
        .list(recursive: true)
        .where((e) => e is File)
        .cast<File>()
        .toList();
    final saved = files.single;
    await File('${saved.path}.tmp').writeAsString('{');
    expect(await store.read('account-a'), hasLength(1));
    await saved.writeAsString('{');
    final restored = box();
    await restored.start();
    expect(restored.ready, isFalse);
    expect(restored.error, isNotNull);
    expect(await saved.exists(), isTrue);
    expect(repository.creates, 0);
  });

  test('동일 ID 저장과 경로 탈출 차단, 계정별 저장 공간 분리', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    await expectLater(enqueue(outbox), throwsStateError);
    await expectLater(enqueue(outbox, id: '../escape'), throwsStateError);
    expect(await store.read('account-b'), isEmpty);
    expect(await store.read('account-a'), hasLength(1));
  });

  test('연결 이벤트가 누락되어도 재검사로 복구하고 오류 백오프는 유지', () async {
    final outbox = box();
    await outbox.start();
    await enqueue(outbox);
    repository.lookupError = FirebaseFunctionsException(
      code: 'unavailable',
      message: 'temporary',
    );
    await connect(outbox);
    await outbox.refreshConnection(force: false);
    expect(repository.lookups, 1);
    network.online = false;
    await outbox.refreshConnection(force: false);
    network.online = true;
    repository.lookupError = null;
    await outbox.refreshConnection(force: false);
    expect(repository.creates, 1);
    expect(outbox.requests, isEmpty);
  });

  test('Callable 통신 실패에서 SDK 원문을 표시하지 않고 한국어로 안내', () {
    expect(
      friendlyError(
        FirebaseFunctionsException(code: 'unavailable', message: 'UNAVAILABLE'),
      ),
      '네트워크 연결을 확인한 후 다시 시도해 주세요.',
    );
    expect(
      friendlyError(
        FirebaseFunctionsException(
          code: 'unknown',
          message: 'java.lang.InternalException',
        ),
      ),
      '처리 결과를 확인하지 못했어요. 잠시 후 다시 확인해 주세요.',
    );
  });

  test('기기 보관 한도 초과 시 기존 10개를 삭제하거나 새 요청을 전송하지 않음', () async {
    final outbox = box();
    await outbox.start();
    for (var i = 0; i < 10; i++) {
      await enqueue(outbox, id: 'request-$i');
    }
    await expectLater(
      enqueue(outbox, id: 'request-over-limit'),
      throwsStateError,
    );
    expect(await store.read('account-a'), hasLength(10));
    expect(repository.lookups + repository.uploads + repository.creates, 0);
  });

  test('온라인 등록은 저장 잠금을 해제한 즉시 전송하고 주기 타이머를 기다리지 않음', () async {
    final outbox = box();
    await outbox.start();
    await connect(outbox);
    final completed = outbox.completed.first.timeout(
      const Duration(seconds: 2),
    );
    await enqueue(outbox);
    expect((await completed).id, 'account-a_stable-id');
    expect(repository.creates, 1);
  });

  testWidgets('대기함은 등록 완료와 구분하여 오프라인·글자 200%에서도 표시', (tester) async {
    final outbox = box();
    await tester.runAsync(() async {
      await outbox.start();
      await enqueue(outbox);
    });
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: OutboxPanel(outbox: outbox),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('전송 대기 1개'), findsOneWidget);
    expect(find.text('전송 대기 중'), findsOneWidget);
    expect(find.text('모집을 등록했어요'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('서버 목록 조회가 실패해도 오프라인 모집 작성 버튼 사용 가능', (tester) async {
    final outbox = box();
    await tester.runAsync(outbox.start);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: HomeScreen(repository: repository, outbox: outbox),
      ),
    );
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '모집 만들기'),
    );
    expect(button.onPressed, isNotNull);
    await tester.tap(find.text('내 모집'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '새 모집 만들기'))
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('실제 3단계 폼에서 오프라인 등록 → 내 모집 대기 → 복구 후 서버 완료', (tester) async {
    final previousPicker = ImagePickerPlatform.instance;
    ImagePickerPlatform.instance = TestPhotoPicker(
      File('assets/images/eggs.png').readAsBytesSync(),
    );
    addTearDown(() => ImagePickerPlatform.instance = previousPicker);
    final outbox = box();
    await tester.runAsync(outbox.start);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        locale: const Locale('ko', 'KR'),
        supportedLocales: const [Locale('ko', 'KR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: HomeScreen(repository: repository, outbox: outbox),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('모집 만들기'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('제품 사진 추가'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('사진 변경'), findsOneWidget);
    for (final entry in {
      '제품명': '함께 나눌 달걀',
      '대용량 수량': '30구',
      '전체 제품 가격 (원)': '9900',
      '예상 1인 비용 (원)': '3300',
    }.entries) {
      final field = find.widgetWithText(TextFormField, entry.key);
      await tester.ensureVisible(field);
      await tester.enterText(field, entry.value);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('다음 단계  →'));
    await tester.pumpAndSettle();
    expect(find.text('함께할 조건을 정해요'), findsOneWidget);
    await tester.tap(find.text('다음 단계  →'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('select-gate')));
    await tester.tap(find.byKey(const Key('select-gate')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('모집 등록하기'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('전송 대기 1개'), findsOneWidget);
    expect(outbox.requests.single.data['quantity'], '30구');
    expect(repository.creates, 0);
    await tester.runAsync(() => connect(outbox));
    await tester.pumpAndSettle();
    expect(repository.creates, 1);
    expect(outbox.requests, isEmpty);
    expect(find.text('함께 나눌 달걀 · 모집을 등록했어요'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('자동 갱신 중 등록이 완료되면 이전 응답 뒤 서버 목록을 다시 조회', (tester) async {
    final refreshing = RefreshDuringCreateRepository();
    repository = refreshing;
    final outbox = box();
    await tester.runAsync(() async {
      await outbox.start();
      await enqueue(outbox);
    });
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: HomeScreen(repository: repository, outbox: outbox),
      ),
    );
    await tester.pumpAndSettle();
    expect(refreshing.listCalls, 1);
    final staleResponse = Completer<List<Recruitment>>();
    refreshing.blockedRefresh = staleResponse;
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(refreshing.listCalls, 2);

    await tester.runAsync(() => connect(outbox));
    expect(repository.records, hasLength(1));
    expect(outbox.requests, isEmpty);
    refreshing.blockedRefresh = null;
    staleResponse.complete([]);
    await tester.pumpAndSettle();
    expect(refreshing.listCalls, 3);
    expect(find.text('오프라인 달걀'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
