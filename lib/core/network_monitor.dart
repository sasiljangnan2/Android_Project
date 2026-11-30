import 'package:connectivity_plus/connectivity_plus.dart';

abstract interface class NetworkMonitor {
  Future<bool> get available;
  Stream<bool> get changes;
}

class ConnectivityNetworkMonitor implements NetworkMonitor {
  final _connectivity = Connectivity();

  bool _connected(List<ConnectivityResult> result) =>
      result.any((type) => type != ConnectivityResult.none);

  @override
  Future<bool> get available async =>
      _connected(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_connected).distinct();
}
