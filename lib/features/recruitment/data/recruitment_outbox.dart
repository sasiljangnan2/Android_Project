import 'dart:async';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../core/errors.dart';
import '../../../core/network_monitor.dart';
import '../domain/pending_recruitment.dart';
import '../domain/recruitment.dart';
import 'pending_store.dart';
import 'repository.dart';

/// Account-scoped creation queue. Participation and chat never enter this queue.
class RecruitmentOutbox extends ChangeNotifier {
  RecruitmentOutbox({
    required this.repository,
    required this.store,
    required this.network,
    required this.uid,
    this.pollInterval = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final RecruitmentRepository repository;
  final PendingRecruitmentStore store;
  final NetworkMonitor network;
  final String uid;
  final Duration pollInterval;
  final DateTime Function() now;
  final _requests = <String, PendingRecruitment>{};
  final _saving = <String>{};
  final _attempts = <String, int>{};
  final _nextAttempt = <String, DateTime>{};
  final _completed = StreamController<Recruitment>.broadcast(sync: true);
  StreamSubscription<bool>? _subscription;
  Timer? _timer;
  Future<void>? _running;
  bool _disposed = false, _active = true, _online = true, _ready = false;
  bool _again = false;
  String? _sending, _error;

  List<PendingRecruitment> get requests => List.unmodifiable(_requests.values);
  Stream<Recruitment> get completed => _completed.stream;
  String? get sending => _sending;
  String? get error => _error;
  bool get ready => _ready;
  bool get online => _online;
  bool get _current => !_disposed && repository.uid == uid;

  Future<void> start() async {
    if (_disposed || _subscription != null) return;
    _subscription = network.changes.listen((online) {
      final recovered = !_online && online;
      _online = online;
      if (_current) notifyListeners();
      if (recovered) unawaited(flush(force: true));
    }, onError: (Object _) {});
    _timer = Timer.periodic(pollInterval, (_) {
      if (_current && _active && _ready && _requests.isNotEmpty) {
        unawaited(refreshConnection(force: false));
      }
    });
    await restore();
  }

  Future<void> restore() async {
    try {
      final saved = await store.read(uid);
      if (!_current) return;
      _requests.addEntries(saved.map((r) => MapEntry(r.requestId, r)));
      _ready = true;
      _error = null;
      notifyListeners();
      await refreshConnection();
    } catch (_) {
      if (!_current) return;
      _error = '전송 대기함을 열지 못했어요. 저장 공간을 확인하고 다시 시도해 주세요. 저장된 요청은 유지돼요.';
      notifyListeners();
    }
  }

  Future<void> refreshConnection({bool force = true}) async {
    final wasOnline = _online;
    try {
      _online = await network.available;
    } catch (_) {
      // An unavailable connectivity plugin is not proof of an offline server.
      _online = true;
    }
    if (!_current) return;
    notifyListeners();
    await flush(force: force || (!wasOnline && _online));
  }

  void setActive(bool active) {
    _active = active;
    if (active) unawaited(refreshConnection());
  }

  Future<PendingRecruitment> enqueue({
    required String requestId,
    required Map<String, dynamic> data,
    required Uint8List photo,
  }) async {
    if (!_current || !_ready) throw StateError('전송 대기함을 먼저 확인해 주세요.');
    if (_requests.containsKey(requestId) || !_saving.add(requestId)) {
      throw StateError('이미 저장한 등록 요청이에요. 내 모집에서 확인해 주세요.');
    }
    try {
      if (_requests.length + _saving.length > 10) {
        throw StateError('전송 대기 요청은 10개까지 보관할 수 있어요. 기존 요청을 먼저 확인해 주세요.');
      }
      if (photo.isEmpty || photo.length > 5 * 1024 * 1024) {
        throw StateError('5MB 이하의 제품 사진을 선택해 주세요.');
      }
      final request = PendingRecruitment(
        uid: uid,
        requestId: requestId,
        data: data,
        photo: photo,
        savedAt: now(),
      );
      if (!request.deadline.isAfter(now())) {
        throw StateError('미래의 마감 시각을 선택해 주세요.');
      }
      // No network side effect is allowed until text AND photo have been flushed.
      await store.write(request);
      if (!_current) throw StateError('저장한 계정으로 다시 로그인해 요청을 확인해 주세요.');
      _requests[requestId] = request;
      _error = null;
      notifyListeners();
      return request;
    } finally {
      _saving.remove(requestId);
      if (_current) unawaited(flush());
    }
  }

  Future<void> retry(String requestId) async {
    if (!_current) return;
    _nextAttempt.remove(requestId);
    await refreshConnection();
    // Needs-attention requests only retry following an explicit user action.
    await flush(force: true, reviewId: requestId);
  }

  Future<void> discard(String requestId) async {
    final request = _requests[requestId];
    if (!_current ||
        request == null ||
        !request.canDiscard ||
        _sending != null) {
      throw StateError('등록 결과를 먼저 확인해 주세요.');
    }
    if (!_saving.add(requestId)) return;
    try {
      await store.delete(request);
      if (!_current) return;
      _requests.remove(requestId);
      notifyListeners();
    } finally {
      _saving.remove(requestId);
    }
  }

  Future<void> flush({bool force = false, String? reviewId}) {
    if (!_current || !_ready || !_active || !_online) return Future.value();
    if (_running != null) {
      _again = _again || force;
      return _running!;
    }
    final future = _drain(force: force, reviewId: reviewId);
    _running = future;
    return future.whenComplete(() {
      _running = null;
      if (_again && _current) {
        _again = false;
        unawaited(flush(force: true));
      }
    });
  }

  Future<void> _drain({required bool force, String? reviewId}) async {
    for (final request in requests) {
      if (!_current || !_active || !_online) break;
      if (_saving.contains(request.requestId)) continue;
      if (request.state == PendingRecruitmentState.needsAttention &&
          request.requestId != reviewId) {
        continue;
      }
      if (!force &&
          (_nextAttempt[request.requestId]?.isAfter(now()) ?? false)) {
        continue;
      }
      _sending = request.requestId;
      notifyListeners();
      try {
        Recruitment? result;
        // Always reconcile first, including after a restart and after expiry.
        try {
          result = await repository
              .get(request.recruitmentId)
              .timeout(const Duration(seconds: 5));
        } catch (e) {
          if (!isMissing(e)) rethrow;
        }
        if (!_current) return;
        if (result == null) {
          if (!request.deadline.isAfter(now())) {
            await _attention(
              request,
              '연결을 기다리는 동안 마감 시각이 지났어요. 새 마감으로 다시 작성해 주세요.',
              canDiscard: true,
            );
            continue;
          }
          final path = await repository
              .upload(request.requestId, request.photo)
              .timeout(const Duration(seconds: 5));
          if (!_current) return;
          try {
            result = await repository
                .create(request.requestId, {...request.data, 'photo': path})
                .timeout(const Duration(seconds: 5));
          } catch (e) {
            if (isDefiniteRejection(e)) {
              await _attention(request, friendlyError(e), canDiscard: true);
              continue;
            }
            rethrow;
          }
        }
        if (!_current) return;
        if (result.id != request.recruitmentId || result.ownerId != uid) {
          throw StateError('등록 결과의 계정을 확인하지 못했어요. 다시 로그인해 주세요.');
        }
        // A failed delete keeps the request for the next idempotent lookup.
        await store.delete(request);
        if (!_current) return;
        _requests.remove(request.requestId);
        _attempts.remove(request.requestId);
        _nextAttempt.remove(request.requestId);
        _error = null;
        _completed.add(result);
      } catch (e) {
        if (!_current) return;
        if (isDefiniteRejection(e) ||
            e is FirebaseException &&
                const {
                  'unauthorized',
                  'unauthenticated',
                  'canceled',
                }.contains(e.code)) {
          await _attention(
            request,
            '등록 결과를 확인할 수 없어요. 같은 계정으로 로그인하고 다시 확인해 주세요.',
            canDiscard: false,
          );
        } else {
          final attempt = (_attempts[request.requestId] ?? 0) + 1;
          _attempts[request.requestId] = attempt;
          _nextAttempt[request.requestId] = now().add(
            Duration(seconds: min(60, 5 * (1 << min(attempt - 1, 4)))),
          );
        }
      } finally {
        _sending = null;
        if (_current) notifyListeners();
      }
    }
  }

  Future<void> _attention(
    PendingRecruitment request,
    String message, {
    required bool canDiscard,
  }) async {
    if (!_current) return;
    final changed = request.attention(message, canDiscard: canDiscard);
    try {
      await store.write(changed);
    } catch (_) {
      _error = '요청 상태를 기기에 저장하지 못했어요. 저장 공간을 확인해 주세요.';
    }
    if (_current) _requests[request.requestId] = changed;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    unawaited(_subscription?.cancel());
    unawaited(_completed.close());
    super.dispose();
  }
}
