import 'package:portal_cliente/models/api_response.dart';

class ApiException implements Exception {
  final String message;
  final ApiError error;
  ApiException(this.message, this.error);

  @override
  String toString() => 'ApiException(${error.code.name}): $message';
}
