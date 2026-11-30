import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hungry_student/core/config.dart';
import 'package:hungry_student/core/firebase_bootstrap.dart';
import 'package:hungry_student/core/network_monitor.dart';
import 'package:hungry_student/core/theme.dart';
import 'package:hungry_student/features/recruitment/data/file_pending_store.dart';
import 'package:hungry_student/features/recruitment/data/firebase_repository.dart';
import 'package:hungry_student/features/recruitment/data/recruitment_outbox.dart';
import 'package:hungry_student/features/recruitment/domain/recruitment.dart';
import 'package:hungry_student/features/recruitment/presentation/home_screen.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class ControlledNetwork implements NetworkMonitor {
  bool connected = false;
  final events = StreamController<bool>.broadcast(sync: true);
  @override
  Future<bool> get available async => connected;
  @override
  Stream<bool> get changes => events.stream;
  void recover() {
    connected = true;
    events.add(true);
  }
}

class LostResponseRepository extends FirebaseRepository {
  int creates = 0;
  @override
  Future<Recruitment> create(
    String requestId,
    Map<String, dynamic> data,
  ) async {
    creates++;
    final result = await super.create(requestId, data);
    if (creates == 1) {
      throw TimeoutException('Injected lost response after server commit');
    }
    return result;
  }
}

Future<void> waitForConnection(NetworkMonitor network, bool expected) async {
  final until = DateTime.now().add(const Duration(seconds: 45));
  while (await network.available != expected) {
    if (DateTime.now().isAfter(until)) {
      throw StateError('Android 네트워크 전환을 확인하지 못했습니다.');
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const physicalNetwork = bool.fromEnvironment('TEST_DEVICE_NETWORK');
  late Directory directory;
  late FilePendingRecruitmentStore store;
  late Uint8List photo;

  Map<String, dynamic> draft(String product) => {
    'product': product,
    'quantity': '30구',
    'price': 9900,
    'estimate': 3300,
    'target': 3,
    'deadline': DateTime.now()
        .add(const Duration(hours: 2))
        .toUtc()
        .toIso8601String(),
    'place': AppConfig.gateName,
    'lat': AppConfig.gate.latitude,
    'lng': AppConfig.gate.longitude,
  };

  setUpAll(() async {
    if (!const bool.fromEnvironment('USE_FIREBASE_EMULATORS') ||
        !const String.fromEnvironment('FIREBASE_PROJECT_ID')
            .startsWith('demo-')) {
      throw StateError('이 검사는 demo 프로젝트의 로컬 에뮬레이터 전용입니다.');
    }
    await initializeFirebase();
    final root = await getApplicationSupportDirectory();
    final testRoot = await Directory('${root.path}/offline-integration')
        .create(recursive: true);
    directory = await testRoot.createTemp('run-');
    store = FilePendingRecruitmentStore(() async => directory);
    photo = (await rootBundle.load('assets/images/eggs.png')).buffer
        .asUint8List();
  });

  testWidgets('Android: 오프라인 저장·복원 후 Storage/Callable/Firestore 자동 등록', (
    tester,
  ) async {
    final repository = FirebaseRepository();
    await repository.signOut();
    await repository.signIn(
      'offline-${const Uuid().v4()}@example.com',
      'OfflineTest123!',
      register: true,
    );
    await repository.list(AppConfig.gate, 2000);
    final controlled = ControlledNetwork();
    final NetworkMonitor network = physicalNetwork
        ? ConnectivityNetworkMonitor()
        : controlled;
    if (physicalNetwork) {
      debugPrint('OFFLINE_E2E_WAIT_AIRPLANE_ON');
      await waitForConnection(network, false);
    }
    final first = RecruitmentOutbox(
      repository: repository,
      store: store,
      network: network,
      uid: repository.uid!,
    );
    await first.start();
    final requestId = const Uuid().v4();
    await first.enqueue(
      requestId: requestId,
      data: draft('오프라인 통합검증 달걀'),
      photo: photo,
    );
    expect(first.requests.single.requestId, requestId);
    first.dispose();
    final restored = RecruitmentOutbox(
      repository: repository,
      store: store,
      network: network,
      uid: repository.uid!,
    );
    addTearDown(restored.dispose);
    await restored.start();
    expect(restored.requests.single.photo, photo);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ko', 'KR')],
        home: HomeScreen(repository: repository, outbox: restored),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('내 모집'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('전송 대기 1개'), findsOneWidget);
    final completed = restored.completed.first.timeout(
      const Duration(seconds: 60),
      onTimeout: () => throw StateError(
        '대기 상태: ${restored.requests.map((r) => '${r.state.name}: ${r.message}').join(', ')}; online=${restored.online}; error=${restored.error}',
      ),
    );
    if (physicalNetwork) {
      debugPrint('OFFLINE_E2E_WAIT_AIRPLANE_OFF');
    } else {
      controlled.recover();
    }
    final result = await completed;
    expect(result.id, '${repository.uid}_$requestId');
    expect((await repository.get(result.id)).product, '오프라인 통합검증 달걀');
    expect(await repository.photo(result.photo), photo);
    final listed = await repository.list(AppConfig.gate, 2000);
    expect(listed.where((item) => item.id == result.id), hasLength(1));
    expect(await store.read(repository.uid!), isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('전송 대기 1개'), findsNothing);
    expect(find.text('오프라인 통합검증 달걀'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await controlled.events.close();
    await repository.signOut();
  });

  testWidgets('실제 서버 저장 후 응답 유실·대기함 복원 시 서버 문서 한 건', (tester) async {
    final repository = LostResponseRepository();
    await repository.signIn(
      'lost-${const Uuid().v4()}@example.com',
      'OfflineTest123!',
      register: true,
    );
    final network = ControlledNetwork();
    final first = RecruitmentOutbox(
      repository: repository,
      store: store,
      network: network,
      uid: repository.uid!,
    );
    await first.start();
    final requestId = const Uuid().v4();
    await first.enqueue(
      requestId: requestId,
      data: draft('응답 유실 통합검증'),
      photo: photo,
    );
    network.connected = true;
    await first.refreshConnection();
    expect(first.requests, hasLength(1));
    first.dispose();
    final restored = RecruitmentOutbox(
      repository: repository,
      store: store,
      network: network,
      uid: repository.uid!,
    );
    addTearDown(restored.dispose);
    await restored.start();
    expect(restored.requests, isEmpty);
    expect(repository.creates, 1);
    expect(
      (await repository.list(
        AppConfig.gate,
        2000,
      )).where((item) => item.id == '${repository.uid}_$requestId'),
      hasLength(1),
    );
    await network.events.close();
    await repository.signOut();
  });
}
