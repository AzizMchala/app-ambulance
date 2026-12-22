import 'package:dio/dio.dart';

class AppFailure implements Exception {
  final String message;
  final String? code;

  const AppFailure(this.message, {this.code});

  @override
  String toString() => message;
}

String failureMessage(dynamic error) {
  if (error is AppFailure) {
    return error.message;
  }
  if (error is DioException) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return "Délai d'attente dépassé. Veuillez vérifier votre connexion.";
      case DioExceptionType.badResponse:
        final data = error.response?.data;
        if (data is Map && data.containsKey('message')) {
          return data['message'].toString();
        }
        return "Erreur serveur (${error.response?.statusCode ?? 500}).";
      case DioExceptionType.connectionError:
        return "Impossible de se connecter au serveur.";
      default:
        return "Une erreur réseau s'est produite. Mode hors-ligne actif.";
    }
  }
  return error?.toString() ?? "Une erreur inattendue est survenue.";
}
