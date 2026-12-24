import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/voice_triage_result.dart';

/// Dépôt chargé d'envoyer la dictée vocale au moteur de triage IA du serveur
/// (avec repli clinique hors-ligne en cas d'indisponibilité réseau ou route absente).
class TriageRepository {
  const TriageRepository(this._dio);

  final Dio _dio;

  Future<VoiceTriageResult> analyzeVoiceEmergency(String transcript) async {
    try {
      return await guardApi(() async {
        final response = await _dio.post<Object?>(
          '/api/triage/voice',
          data: {'transcript': transcript.trim()},
        );
        return VoiceTriageResult.fromJson((response.data! as Map).cast<String, Object?>());
      });
    } on NetworkFailure {
      return VoiceTriageLocalFallback.analyze(transcript);
    } on NotFoundFailure {
      return VoiceTriageLocalFallback.analyze(transcript);
    } on ServerFailure {
      return VoiceTriageLocalFallback.analyze(transcript);
    }
  }

  Future<List<VoiceTriageResult>> listHistory() async {
    try {
      return await guardApi(() async {
        final response = await _dio.get<Object?>('/api/triage');
        final raw = response.data;
        if (raw is! List) return const <VoiceTriageResult>[];
        return raw
            .whereType<Map<Object?, Object?>>()
            .map((m) => VoiceTriageResult.fromJson(m.cast<String, Object?>()))
            .toList();
      });
    } on AppFailure {
      return const <VoiceTriageResult>[];
    }
  }
}

final triageRepositoryProvider = Provider<TriageRepository>(
  (ref) => TriageRepository(ref.watch(dioProvider)),
);

/// Historique partagé des triages vocaux IA (session locale + serveur).
class TriageHistoryNotifier extends Notifier<List<VoiceTriageResult>> {
  @override
  List<VoiceTriageResult> build() => const [];

  void addResult(VoiceTriageResult result) {
    state = [result, ...state.where((item) => item.id != result.id)];
  }

  void mergeRemote(List<VoiceTriageResult> remote) {
    final map = <String, VoiceTriageResult>{};
    for (final r in state) {
      map[r.id] = r;
    }
    for (final r in remote) {
      map.putIfAbsent(r.id, () => r);
    }
    final list = map.values.toList()..sort((a, b) => b.dispatchedAt.compareTo(a.dispatchedAt));
    state = list;
  }
}

final triageHistoryProvider = NotifierProvider<TriageHistoryNotifier, List<VoiceTriageResult>>(
  TriageHistoryNotifier.new,
);
