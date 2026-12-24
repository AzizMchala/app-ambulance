import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'token_store.dart';

/// Flux diffusé lorsque le serveur répond 401 sur une route protégée.
final sessionExpiredProvider = Provider<StreamController<void>>((ref) {
  final controller = StreamController<void>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

/// Client Dio unique de l'application avec injection automatique du jeton JWT.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      sendTimeout: AppConfig.receiveTimeout,
      headers: {'Accept': 'application/json'},
    ),
  );
  dio.interceptors.add(
    AuthInterceptor(
      tokens: ref.watch(tokenStoreProvider),
      onUnauthorized: () => ref.read(sessionExpiredProvider).add(null),
    ),
  );
  if (kDebugMode) dio.interceptors.add(SafeLogInterceptor());
  ref.onDispose(dio.close);
  return dio;
});

/// Intercepteur JWT : ajoute `Authorization: Bearer ...` hors routes publiques.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.tokens, required this.onUnauthorized});

  final TokenStore tokens;
  final void Function() onUnauthorized;

  static const publicPaths = {'/api/auth/login', '/api/auth/register'};

  static bool isPublic(String path) => publicPaths.contains(path);

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!isPublic(options.path)) {
      final token = await tokens.read();
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response?.statusCode == 401 && !isPublic(err.requestOptions.path)) {
      onUnauthorized();
    }
    handler.next(err);
  }
}

/// Journaux sûrs en développement (jamais de corps ni de jeton dans les logs).
class SafeLogInterceptor extends Interceptor {
  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    debugPrint('API ${response.statusCode} ${response.requestOptions.method} ${response.requestOptions.path}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    debugPrint(
      'API ${err.response?.statusCode ?? err.type.name} ${err.requestOptions.method} ${err.requestOptions.path}',
    );
    handler.next(err);
  }
}
