import 'package:flutter/material.dart';

import '../../../core/config.dart';
import '../../../core/errors.dart';
import '../data/recruitment_outbox.dart';
import '../domain/pending_recruitment.dart';
import 'widgets.dart';

class OutboxPanel extends StatelessWidget {
  const OutboxPanel({super.key, required this.outbox});
  final RecruitmentOutbox outbox;

  Future<void> _discard(
    BuildContext context,
    PendingRecruitment request,
  ) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('등록 요청을 삭제할까요?'),
        content: const Text('등록되지 않은 요청과 기기에 보관한 사진을 삭제해요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('유지하기'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('요청 삭제'),
          ),
        ],
      ),
    );
    if (discard != true) return;
    try {
      await outbox.discard(request.requestId);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: outbox,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outbox.error != null) ...[
          Notice(outbox.error!, error: true),
          TextButton(
            onPressed: outbox.restore,
            child: const Text('전송 대기함 다시 열기'),
          ),
        ],
        if (!outbox.ready && outbox.error == null)
          const Padding(
            padding: EdgeInsets.all(12),
            child: BusyLabel('전송 대기함 확인 중'),
          ),
        if (outbox.requests.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            '전송 대기 ${outbox.requests.length}개',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            '사진과 입력 내용을 기기에 보관했어요. 서버 등록 전에는 다른 사람에게 보이지 않아요.',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 12),
          for (final request in outbox.requests)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      request.product,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${request.data['place']} · 마감 ${localTime(request.deadline)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      outbox.sending == request.requestId
                          ? '등록 결과 확인 중'
                          : request.state ==
                                PendingRecruitmentState.needsAttention
                          ? '확인이 필요해요'
                          : '전송 대기 중',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      request.message ??
                          (outbox.online
                              ? '연결과 서버 응답을 확인하며 자동으로 다시 시도해요.'
                              : '네트워크에 연결되면 자동으로 등록해요.'),
                      style: const TextStyle(height: 1.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      children: [
                        TextButton(
                          key: ValueKey('retry-${request.requestId}'),
                          onPressed: outbox.sending != null
                              ? null
                              : () => outbox.retry(request.requestId),
                          child: const Text('다시 확인'),
                        ),
                        if (request.canDiscard)
                          TextButton(
                            onPressed: outbox.sending != null
                                ? null
                                : () => _discard(context, request),
                            child: const Text('요청 삭제'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}
