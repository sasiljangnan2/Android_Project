import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hungry_student/features/recruitment/data/demo_repository.dart';
import 'package:hungry_student/features/recruitment/domain/recruitment.dart';
import 'package:hungry_student/features/recruitment/presentation/detail_screen.dart';
import 'package:hungry_student/features/recruitment/presentation/home_screen.dart';
import 'package:hungry_student/features/recruitment/presentation/widgets.dart';
import 'package:latlong2/latlong.dart';

class ChangingRepository extends DemoRepository {
  bool changed = false;
  bool failGet = false;
  int listCalls = 0;
  int getCalls = 0;

  Recruitment _current(Recruitment item) {
    if (!changed || item.product != '달걀 30구 같이 나눠요') return item;
    return Recruitment(
      id: item.id,
      product: item.product,
      quantity: item.quantity,
      price: item.price,
      estimate: item.estimate,
      target: item.target,
      ownerId: item.ownerId,
      members: [...item.members, 'another-student'],
      deadline: item.deadline,
      place: item.place,
      point: item.point,
      photo: item.photo,
      status: 'matched',
    );
  }

  @override
  Future<List<Recruitment>> list(LatLng center, int radius) async {
    listCalls++;
    return (await super.list(center, radius)).map(_current).toList();
  }

  @override
  Future<Recruitment> get(String id) async {
    getCalls++;
    if (failGet) throw StateError('연결 실패');
    return _current(await super.get(id));
  }
}

void main() {
  testWidgets('다른 참여자의 매칭이 목록에 자동 반영된다', (tester) async {
    final repository = ChangingRepository();
    await repository.signIn(
      DemoRepository.demoEmail,
      DemoRepository.demoPassword,
    );
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(repository: repository)),
    );
    await tester.pumpAndSettle();
    final card = find.ancestor(
      of: find.text('달걀 30구 같이 나눠요'),
      matching: find.byType(RecruitmentCard),
    );
    expect(
      find.descendant(of: card, matching: find.text('모집 중 · 2/3명')),
      findsOneWidget,
    );

    repository.changed = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(
      find.descendant(of: card, matching: find.text('매칭 완료 · 3/3명')),
      findsOneWidget,
    );

    final calls = repository.listCalls;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 30));
    expect(repository.listCalls, calls);
  });

  testWidgets('열린 상세가 자동 갱신되고 실패하면 참여를 잠근다', (tester) async {
    final repository = ChangingRepository();
    await repository.signIn(
      DemoRepository.demoEmail,
      DemoRepository.demoPassword,
    );
    final item = (await repository.list(
      const LatLng(37.58323278825486, 127.01038751364028),
      2000,
    )).firstWhere((r) => r.product == '달걀 30구 같이 나눠요');
    await tester.pumpWidget(
      MaterialApp(
        home: DetailScreen(repository: repository, id: item.id),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('join-recruitment')), findsOneWidget);

    repository.failGet = true;
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('최신 상태 다시 확인하기'), findsOneWidget);
    expect(find.byKey(const Key('join-recruitment')), findsNothing);

    repository.failGet = false;
    repository.changed = true;
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    expect(find.text('매칭 완료 · 3/3명'), findsOneWidget);
    expect(find.byKey(const Key('join-recruitment')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
