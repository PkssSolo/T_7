import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:newapp/core/config/api_config.dart';

class NetworkService extends GetxService {
  final Connectivity _connectivity;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final Uri _probeUri;

  final RxBool isOnline = false.obs;
  final RxBool isChecking = false.obs;
  final RxBool isOfflineSimulated = false.obs;
  final Rx<ConnectivityResult> connectionType = ConnectivityResult.none.obs;
  final Rxn<DateTime> lastCheckedAt = Rxn<DateTime>();

  StreamSubscription<ConnectivityResult>? _subscription;

  NetworkService({
    Connectivity? connectivity,
    http.Client? httpClient,
    Uri? probeUri,
    bool initialOnline = false,
  })  : _connectivity = connectivity ?? Connectivity(),
        _httpClient = httpClient ?? http.Client(),
        _ownsHttpClient = httpClient == null,
        _probeUri = probeUri ?? ApiConfig.probeUri() {
    isOnline.value = initialOnline;
  }

  @override
  void onInit() {
    super.onInit();
    _initConnectivityListener();
    checkConnection();
  }

  void _initConnectivityListener() {
    try {
      _subscription = _connectivity.onConnectivityChanged.listen(
        (ConnectivityResult result) {
          connectionType.value = result;
          checkConnection(knownResult: result);
        },
        onError: (_) {},
      );
    } catch (_) {
      // Safe fallback in headless test environments without platform channels.
    }
  }

  Future<bool> checkConnection({ConnectivityResult? knownResult}) async {
    isChecking.value = true;
    try {
      if (isOfflineSimulated.value) {
        isOnline.value = false;
        lastCheckedAt.value = DateTime.now();
        return false;
      }

      ConnectivityResult result;
      if (knownResult != null) {
        result = knownResult;
      } else {
        try {
          result = await _connectivity.checkConnectivity();
        } catch (_) {
          result = ConnectivityResult.none;
        }
      }
      connectionType.value = result;

      if (result == ConnectivityResult.none) {
        isOnline.value = false;
        lastCheckedAt.value = DateTime.now();
        return false;
      }

      final reachable = await _probeReachability();
      isOnline.value = reachable;
      lastCheckedAt.value = DateTime.now();
      return reachable;
    } finally {
      isChecking.value = false;
    }
  }

  Future<bool> _probeReachability() async {
    try {
      final response = await _httpClient
          .head(_probeUri)
          .timeout(const Duration(seconds: 4));
      return response.statusCode >= 200 && response.statusCode < 500;
    } on TimeoutException {
      return false;
    } on SocketException {
      return false;
    } on http.ClientException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setSimulatedOffline(bool offline) async {
    isOfflineSimulated.value = offline;
    await checkConnection();
  }

  Future<void> toggleSimulatedOffline() async {
    await setSimulatedOffline(!isOfflineSimulated.value);
  }

  String get connectionLabel {
    if (isOfflineSimulated.value) {
      return 'Simulated Offline';
    }
    switch (connectionType.value) {
      case ConnectivityResult.wifi:
        return 'Wi-Fi';
      case ConnectivityResult.mobile:
        return 'Mobile Data';
      case ConnectivityResult.ethernet:
        return 'Ethernet';
      case ConnectivityResult.bluetooth:
        return 'Bluetooth';
      case ConnectivityResult.vpn:
        return 'VPN';
      case ConnectivityResult.other:
        return 'Connected';
      case ConnectivityResult.none:
        return 'No Network';
    }
  }

  @override
  void onClose() {
    _subscription?.cancel();
    if (_ownsHttpClient) {
      _httpClient.close();
    }
    super.onClose();
  }
}
