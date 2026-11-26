import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/services/api_exception.dart';

typedef TokenProvider = Future<String?> Function(bool refresh);

class ApiClient {
  ApiClient({required this._httpClient, required this._baseUrl, this.getToken});

  final http.Client _httpClient;
  final String _baseUrl;
  final TokenProvider? getToken;
  static const _timeout = Duration(seconds: 30);

  ApiException _exception(ApiErrorCode code, String message) =>
      ApiException(message, ApiError(code: code, message: message));

  /// Método público: lo llaman los repositories. Hace una llamada y, si el
  /// token ha caducado o es inválido, repite UNA vez con un token renovado.
  Future<T> post<T>(
    String action, {
    Map<String, dynamic> data = const {},
    bool auth = true,
    required T Function(Object?) fromData,
  }) async {
    try {
      return await _send(action, data: data, auth: auth, fromData: fromData);
    } on ApiException catch (e) {
      final tokenProblem =
          e.error.code == ApiErrorCode.authExpired ||
          e.error.code == ApiErrorCode.authInvalid;
      if (!auth || !tokenProblem) rethrow;
      // Seguro repetir: el servidor rechaza el token antes de hacer nada.
      return _send(
        action,
        data: data,
        auth: auth,
        fromData: fromData,
        refreshToken: true,
      );
    }
  }

  /// Un único intento de llamada (sin reintentos).
  Future<T> _send<T>(
    String action, {
    Map<String, dynamic> data = const {},
    bool auth = true,
    required T Function(Object?) fromData,
    bool refreshToken = false,
  }) async {
    // 1. El cuerpo del mensaje (el "envoltorio" del contrato)
    final body = <String, dynamic>{
      'action': action,
      'apiVersion': '1',
      'data': data,
    };

    // 2. Si la acción requiere sesión, añadimos el token
    if (auth) {
      final token = await getToken?.call(refreshToken);
      if (token == null) {
        throw _exception(ApiErrorCode.authRequired, 'No hay sesión iniciada');
      }
      body['idToken'] = token;
    }

    // 3. Enviamos y, si hay redirección, la seguimos
    http.Response response;
    try {
      response = await _httpClient
          .post(
            Uri.parse(_baseUrl),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_timeout);

      if (response.statusCode >= 300 && response.statusCode < 400) {
        final location = response.headers['location'];
        if (location == null) {
          throw _exception(ApiErrorCode.unknown, 'Redirección sin destino');
        }
        // GET, nunca otro POST: el POST ya ejecutó la acción
        response = await _httpClient.get(Uri.parse(location)).timeout(_timeout);
      }
    } on TimeoutException {
      throw _exception(
        ApiErrorCode.timeout,
        'El servidor tarda demasiado en responder',
      );
    } on SocketException {
      throw _exception(
        ApiErrorCode.networkError,
        'Sin conexión. Revisa tu red',
      );
    } on http.ClientException {
      throw _exception(
        ApiErrorCode.networkError,
        'Sin conexión. Revisa tu red',
      );
    }

    // 4. Decodificamos (bodyBytes + utf8 para no romper las tildes)
    final Map<String, dynamic> decoded;
    try {
      decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw _exception(
        ApiErrorCode.unknown,
        'Respuesta no válida del servidor',
      );
    }
    final result = ApiResponse<T>.fromJson(decoded, fromData);

    // 5. El contrato dice: mira siempre "ok", no el código HTTP
    if (!result.ok) {
      final error =
          result.error ??
          const ApiError(
            code: ApiErrorCode.unknown,
            message: 'Error desconocido',
          );
      throw ApiException(error.message, error);
    }

    // 6. Devolvemos los datos ya convertidos
    return result.data as T;
  }
}
