import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../../features/intervention_reports/presentation/providers/report_provider.dart';

enum SignalQuality {
  excellent('5G / 4G+ (Signal Fort)', -75),
  good('4G LTE (Signal Correct)', -95),
  weak('3G (Signal Faible)', -108),
  deadZone('Zone Blanche (Hors-Ligne)', -120);

  final String label;
  final int defaultDbm;
  const SignalQuality(this.label, this.defaultDbm);

  bool get isOnline => this != SignalQuality.deadZone;
}

class TelemetryState {
  final SignalQuality signalQuality;
  final int signalDbm;
  final String networkType;
  final bool isOnline;
  final bool isAutoSaving;
  final int pendingSyncCount;
  final DateTime? lastSyncTime;
  final String? bannerMessage;
  final bool showBanner;

  const TelemetryState({
    this.signalQuality = SignalQuality.excellent,
    this.signalDbm = -75,
    this.networkType = '5G / 4G+',
    this.isOnline = true,
    this.isAutoSaving = false,
    this.pendingSyncCount = 0,
    this.lastSyncTime,
    this.bannerMessage,
    this.showBanner = false,
  });

  TelemetryState copyWith({
    SignalQuality? signalQuality,
    int? signalDbm,
    String? networkType,
    bool? isOnline,
    bool? isAutoSaving,
    int? pendingSyncCount,
    DateTime? lastSyncTime,
    String? bannerMessage,
    bool? showBanner,
    bool clearBannerMessage = false,
  }) {
    return TelemetryState(
      signalQuality: signalQuality ?? this.signalQuality,
      signalDbm: signalDbm ?? this.signalDbm,
      networkType: networkType ?? this.networkType,
      isOnline: isOnline ?? this.isOnline,
      isAutoSaving: isAutoSaving ?? this.isAutoSaving,
      pendingSyncCount: pendingSyncCount ?? this.pendingSyncCount,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      bannerMessage: clearBannerMessage ? null : (bannerMessage ?? this.bannerMessage),
      showBanner: showBanner ?? this.showBanner,
    );
  }
}

class TelemetryNotifier extends StateNotifier<TelemetryState> {
  final Ref _ref;
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  TelemetryNotifier(this._ref) : super(const TelemetryState()) {
    _initRealConnectivityListener();
  }

  void _initRealConnectivityListener() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _handleConnectivityResults(results);
    } catch (_) {
      // Fallback online
    }

    // Listen to real-time connectivity changes (WiFi / Mobile Data / None)
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) {
      _handleConnectivityResults(results);
    });
  }

  void _handleConnectivityResults(List<ConnectivityResult> results) {
    final isConnected = results.isNotEmpty && !results.contains(ConnectivityResult.none);

    if (!isConnected) {
      _setDeadZone();
    } else {
      _setOnline(results.first);
    }
    _updatePendingCount();
  }

  void _setDeadZone() {
    final wasOnline = state.isOnline;
    if (wasOnline) {
      state = state.copyWith(
        signalQuality: SignalQuality.deadZone,
        signalDbm: -120,
        networkType: 'Zone Blanche',
        isOnline: false,
        bannerMessage: '📶 Connexion perdue (-120 dBm) — Mode Hors-Ligne Activé (Sauvegarde locale automatique)',
        showBanner: true,
      );
    }
  }

  void _setOnline(ConnectivityResult result) {
    final wasOnline = state.isOnline;
    String netType = '4G / 5G';
    if (result == ConnectivityResult.wifi) {
      netType = 'Wi-Fi / 5G';
    } else if (result == ConnectivityResult.mobile) {
      netType = 'Mobile 4G/5G';
    }

    if (!wasOnline) {
      state = state.copyWith(
        signalQuality: SignalQuality.excellent,
        signalDbm: -75,
        networkType: netType,
        isOnline: true,
        bannerMessage: '✅ Connexion Rétablie — Synchronisation automatique des rapports hors-ligne',
        showBanner: true,
      );
      _triggerAutoSync();
    }
  }

  void _updatePendingCount() {
    final reportState = _ref.read(reportListNotifierProvider);
    final draftsCount = reportState.reports.where((r) => !r.isSubmitted).length;
    state = state.copyWith(pendingSyncCount: draftsCount);
  }

  /// Toggle Dead Zone simulation (also allows manual testing if desired)
  void toggleDeadZoneSimulation() {
    if (state.isOnline) {
      _setDeadZone();
    } else {
      _setOnline(ConnectivityResult.mobile);
    }
  }

  Future<void> _triggerAutoSync() async {
    state = state.copyWith(isAutoSaving: true);
    await Future.delayed(const Duration(milliseconds: 600));

    // Flush all offline drafts to backend MySQL database!
    await _ref.read(reportListNotifierProvider.notifier).syncOfflineDraftsWithBackend();

    final reportState = _ref.read(reportListNotifierProvider);
    final remainingDrafts = reportState.reports.where((r) => !r.isSubmitted).length;

    state = state.copyWith(
      isAutoSaving: false,
      lastSyncTime: DateTime.now(),
      pendingSyncCount: remainingDrafts,
      bannerMessage: '✅ Synchronisation terminée. Rapports transférés dans la base de données.',
      showBanner: true,
    );

    Timer(const Duration(seconds: 4), () {
      dismissBanner();
    });
  }

  void dismissBanner() {
    state = state.copyWith(showBanner: false, clearBannerMessage: true);
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}

final telemetryNotifierProvider = StateNotifierProvider<TelemetryNotifier, TelemetryState>((ref) {
  return TelemetryNotifier(ref);
});
