import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/network/dio_provider.dart';
import 'package:urgences_medicales/core/network/token_store.dart';

class _MemoryTokens implements TokenStore {
  String? value = 'jeton-jwt-test';

  @override
  Future<void> clear() async => value = null;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String token) async => value = token;
}

class _Capture extends RequestInterceptorHandler {
  RequestOptions? sent;

  @override
  void next(RequestOptions requestOptions) => sent = requestOptions;
}

void main() {
  Future<Map<String, dynamic>> headersFor(String path) async {
    final interceptor = AuthInterceptor(tokens: _MemoryTokens(), onUnauthorized: () {});
    final handler = _Capture();
    await interceptor.onRequest(RequestOptions(path: path), handler);
    return handler.sent!.headers;
  }

  test('le jeton Bearer est ajouté sur /api/auth/me, /api/profile et /api/emergency-contacts', () async {
    expect((await headersFor('/api/auth/me'))['Authorization'], 'Bearer jeton-jwt-test');
    expect((await headersFor('/api/profile'))['Authorization'], 'Bearer jeton-jwt-test');
    expect((await headersFor('/api/emergency-contacts'))['Authorization'], 'Bearer jeton-jwt-test');
  });

  test('aucun jeton sur /api/auth/login et /api/auth/register', () async {
    expect((await headersFor('/api/auth/login')).containsKey('Authorization'), isFalse);
    expect((await headersFor('/api/auth/register')).containsKey('Authorization'), isFalse);
  });
}
