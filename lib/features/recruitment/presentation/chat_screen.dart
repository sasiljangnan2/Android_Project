import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config.dart';
import '../../../core/errors.dart';
import '../../../core/theme.dart';
import '../data/repository.dart';
import '../domain/recruitment.dart';
import 'widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.repository, required this.id});
  final RecruitmentRepository repository;
  final String id;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  static const _pageSize = 30;
  static const _refreshInterval = Duration(seconds: 3);
  // `at` is fixed on the server before commit, so a message can become visible
  // slightly after a later one. Re-read a short window and de-duplicate by ID.
  static const _overlap = Duration(seconds: 10);
  final _input = TextEditingController(), _scroll = ScrollController();
  Recruitment? _item;
  List<ChatMessage> _messages = [];
  String? _loadError, _sendError, _olderError, _pendingId, _pendingText;
  bool _loading = true,
      _fetching = false,
      _pollAgain = false,
      _sending = false,
      _allowed = false,
      _loadingOlder = false,
      _hasOlder = false;
  int _unseen = 0;
  Timer? _refreshTimer;
  bool _appActive = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_onScroll);
    // Same rule as Home/Detail: poll only while this screen is on top and the
    // app is in the foreground. Firestore stays closed to clients.
    _refreshTimer = Timer.periodic(_refreshInterval, (_) {
      if (_appActive && _allowed && ModalRoute.of(context)?.isCurrent == true) {
        _poll();
      }
    });
    _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive && _allowed && ModalRoute.of(context)?.isCurrent == true) {
      _poll();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // The list is reversed: offset 0 is the newest message at the bottom.
  bool get _atBottom => !_scroll.hasClients || _scroll.offset < 80;

  void _onScroll() {
    // Listeners can fire during layout; defer state changes past the frame.
    Future.microtask(() {
      if (!mounted || !_scroll.hasClients) return;
      if (_unseen > 0 && _atBottom) setState(() => _unseen = 0);
      if (_scroll.position.extentAfter < 200) _loadOlder();
    });
  }

  void _toBottom() {
    setState(() => _unseen = 0);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  /// Newer messages after the last one we have, or the latest page at first.
  Future<List<ChatMessage>> _fetchNewer() {
    final since = _messages.isEmpty
        ? null
        : _messages.last.at.subtract(_overlap);
    return (since == null
            ? widget.repository.messages(widget.id, limit: _pageSize)
            : widget.repository.messages(widget.id, since: since))
        .timeout(const Duration(seconds: 5));
  }

  /// Applies fetched messages; returns how many were new from other people.
  int _apply(List<ChatMessage> incoming, {required bool firstPage}) {
    final known = {for (final m in _messages) m.key};
    final merged = mergeMessages(_messages, incoming);
    if (firstPage) _hasOlder = incoming.length == _pageSize;
    _messages = merged;
    return incoming
        .where((m) => !known.contains(m.key) && m.uid != widget.repository.uid)
        .length;
  }

  /// Full check: permission + messages. Used at start and for reconnecting.
  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final item = await widget.repository
          .get(widget.id)
          .timeout(const Duration(seconds: 5));
      if (item.status != 'matched' ||
          !item.members.contains(widget.repository.uid)) {
        throw StateError('매칭된 참여자만 채팅할 수 있어요.');
      }
      final firstPage = _messages.isEmpty;
      final incoming = await _fetchNewer();
      if (!mounted) return;
      setState(() {
        _item = item;
        _allowed = true;
        _loadError = null;
        _apply(incoming, firstPage: firstPage);
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _allowed = false;
          _loadError = friendlyError(e);
        });
      }
    } finally {
      _fetching = false;
      if (mounted) setState(() => _loading = false);
      if (_pollAgain && mounted && _allowed) {
        _pollAgain = false;
        _poll();
      }
    }
  }

  /// Background poll: only asks for messages newer than what is on screen.
  Future<void> _poll() async {
    if (_fetching) {
      _pollAgain = true;
      return;
    }
    _fetching = true;
    try {
      final firstPage = _messages.isEmpty;
      final incoming = await _fetchNewer();
      if (!mounted) return;
      final hadError = _loadError != null;
      final before = _messages.length;
      final atBottom = _atBottom;
      final fromOthers = _apply(incoming, firstPage: firstPage);
      if (_messages.length != before || hadError) {
        setState(() {
          _loadError = null;
          if (!atBottom) _unseen += fromOthers;
        });
      }
    } catch (e) {
      if (mounted) {
        // Matching is final, so only a definite rejection revokes the chat.
        // Network errors keep the conversation and retry on the next tick.
        setState(() {
          if (isDefiniteRejection(e)) _allowed = false;
          _loadError = friendlyError(e);
        });
      }
    } finally {
      _fetching = false;
      if (_pollAgain && mounted) {
        _pollAgain = false;
        _poll();
      }
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_hasOlder || _messages.isEmpty) return;
    setState(() {
      _loadingOlder = true;
      _olderError = null;
    });
    try {
      final older = await widget.repository
          .messages(widget.id, before: _messages.first, limit: _pageSize)
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      setState(() {
        _messages = mergeMessages(older, _messages);
        _hasOlder = older.length == _pageSize;
      });
    } catch (e) {
      if (mounted) setState(() => _olderError = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  Future<void> _send() async {
    if (_sending || !_allowed) return;
    final text = _pendingText ?? _input.text.trim();
    if (text.isEmpty || text.length > 1000) return;
    _pendingId ??= const Uuid().v4();
    _pendingText ??= text;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await widget.repository
          .send(widget.id, _pendingId!, _pendingText!)
          .timeout(const Duration(seconds: 5));
      if (!mounted) return;
      setState(() {
        _pendingId = null;
        _pendingText = null;
        _input.clear();
      });
      await _poll();
      if (mounted) _toBottom();
    } catch (e) {
      if (mounted) {
        setState(
          () => _sendError =
              '${friendlyError(e)}\n작성한 메시지는 유지돼요. 같은 메시지로 다시 전송할 수 있어요.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _olderHeader() => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Center(
      child: _loadingOlder
          ? const BusyLabel('이전 대화 불러오는 중')
          : _olderError != null
          ? TextButton.icon(
              onPressed: _loadOlder,
              icon: const Icon(Icons.refresh),
              label: const Text('이전 대화 다시 불러오기'),
            )
          : _hasOlder
          ? TextButton.icon(
              key: const Key('chat-older'),
              onPressed: _loadOlder,
              icon: const Icon(Icons.expand_less),
              label: const Text('이전 대화 불러오기'),
            )
          : Text(
              '대화의 시작이에요',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
    ),
  );

  Widget _bubble(ChatMessage m) {
    final self = m.uid == widget.repository.uid;
    return Align(
      alignment: self ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * .76,
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: self
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (!self)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    m.uid == _item?.ownerId ? '모집자' : '참여 이웃',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: self
                      ? AppColors.lime
                      : Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  m.text,
                  style: TextStyle(
                    color: self
                        ? AppColors.ink
                        : Theme.of(context).colorScheme.onSurface,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                localTime(m.at),
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('참여자 채팅'),
      actions: [
        IconButton(
          tooltip: '참여자 목록',
          onPressed: _allowed && _item != null
              ? () => showParticipants(context, _item!, widget.repository.uid)
              : null,
          icon: const Icon(Icons.people_outline),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          children: [
            if (_item != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: SurfaceCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ProductPhoto(
                        repository: widget.repository,
                        path: _item!.photo,
                        height: 52,
                        width: 52,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _item!.product,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '매칭 완료 · ${_item!.members.length}명 · 예상 ${won(_item!.estimate)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_loadError != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Notice('$_loadError\n연결과 참여 권한을 다시 확인해 주세요.', error: true),
                    TextButton.icon(
                      onPressed: _fetching ? null : () => _load(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('다시 연결하기'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: _loading
                  ? const Center(child: BusyLabel('채팅 불러오는 중'))
                  : _messages.isEmpty
                  ? const SingleChildScrollView(
                      child: EmptyState(
                        title: '첫 인사를 나눠보세요',
                        message: '수령 시간과 장소를 함께 정해요.\n서로 배려하는 대화를 부탁드려요.',
                        icon: Icons.chat_bubble_outline,
                      ),
                    )
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: ListView.builder(
                            controller: _scroll,
                            reverse: true,
                            padding: const EdgeInsets.all(20),
                            itemCount: _messages.length + 1,
                            itemBuilder: (context, index) {
                              if (index == _messages.length) {
                                return _olderHeader();
                              }
                              final m = _messages[_messages.length - 1 - index];
                              return KeyedSubtree(
                                key: ValueKey(m.key),
                                child: _bubble(m),
                              );
                            },
                          ),
                        ),
                        if (_unseen > 0)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 8,
                            child: Center(
                              child: ActionChip(
                                key: const Key('chat-unseen'),
                                avatar: const Icon(
                                  Icons.arrow_downward,
                                  size: 16,
                                ),
                                label: Text('새 메시지 $_unseen개'),
                                onPressed: _toBottom,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (_sendError != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                child: Notice(_sendError!, error: true),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('chat-input'),
                      controller: _input,
                      enabled: _allowed && !_sending && _pendingId == null,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: '수령 약속을 이야기해요',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      key: const Key('chat-send'),
                      onPressed:
                          !_allowed ||
                              _sending ||
                              (_pendingText ?? _input.text.trim()).isEmpty
                          ? null
                          : _send,
                      child: _sending
                          ? const BusyLabel('전송 결과 확인 중')
                          : Text(
                              _pendingId == null ? '메시지 보내기' : '같은 메시지 다시 전송',
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
