import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:portal_cliente/services/api_client.dart';

/// Crea un [ApiClient] cuyo cliente HTTP es falso: responde lo que decida
/// [handler], sin red.
ApiClient buildClient(MockClientHandler handler, {TokenProvider? getToken}) {
  return ApiClient(
    httpClient: MockClient(handler),
    baseUrl: 'https://test.local/exec',
    getToken: getToken,
  );
}

/// Respuesta HTTP 200 con un JSON, como la que devuelve Apps Script.
http.Response jsonResponse(Map<String, dynamic> body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
