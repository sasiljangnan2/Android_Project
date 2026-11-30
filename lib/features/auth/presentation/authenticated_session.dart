import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/network_monitor.dart';
import '../../recruitment/data/pending_store.dart';
import '../../recruitment/data/recruitment_outbox.dart';
import '../../recruitment/data/repository.dart';
import '../../recruitment/presentation/home_screen.dart';

/// Routes belong to the signed-in account and are disposed on sign-out.
class AuthenticatedSession extends StatefulWidget {
  const AuthenticatedSession({
    super.key,
    required this.repository,
    this.pendingStore,
    this.networkMonitor,
  });
  final RecruitmentRepository repository;
  final PendingRecruitmentStore? pendingStore;
  final NetworkMonitor? networkMonitor;
  @override
  State<AuthenticatedSession> createState() => _AuthenticatedSessionState();
}

class _AuthenticatedSessionState extends State<AuthenticatedSession>
    with WidgetsBindingObserver {
  final _navigator = GlobalKey<NavigatorState>();
  RecruitmentOutbox? _outbox;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.pendingStore != null && !widget.repository.isDemo) {
      _outbox = RecruitmentOutbox(
        repository: widget.repository,
        store: widget.pendingStore!,
        network: widget.networkMonitor ?? ConnectivityNetworkMonitor(),
        uid: widget.repository.uid!,
      );
      _outbox!.setActive(
        WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      );
      unawaited(_outbox!.start());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _outbox?.setActive(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _outbox?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => _navigator.currentState?.maybePop(),
    child: Navigator(
      key: _navigator,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) =>
            HomeScreen(repository: widget.repository, outbox: _outbox),
      ),
    ),
  );
}
