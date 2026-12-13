import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/repositories/api_dashboard_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';

import 'test_helpers.dart';

// Parte del ejemplo de docs/API_CONTRACT.md (§5.6). El modelo completo ya se
// prueba en dashboard_model_test.dart: aquí basta con ver que llega.
const _dashboardJson = {
  'period': {'quarterLabel': 'T4 2026', 'daysToClose': 45},
  'confirmed': {'invoiceCount': 12, 'vatBalance': 378.0},
  'provisional': {'invoiceCount': 3, 'vatBalance': -63.0},
};

void main() {
  group('ApiDashboardRepository', () {
    test(
      'getDashboard pide la acción con data vacío y mapea la respuesta',
      () async {
        late Map<String, dynamic> sent;
        final repository = ApiDashboardRepository(
          buildClient((request) async {
            sent = jsonDecode(request.body) as Map<String, dynamic>;
            return jsonResponse({'ok': true, 'data': _dashboardJson});
          }, getToken: (refresh) async => 'token'),
        );

        final dashboard = await repository.getDashboard();

        expect(sent['action'], 'getDashboard');
        expect(sent['data'], isEmpty);
        expect(dashboard.period.quarterLabel, 'T4 2026');
        expect(dashboard.period.daysToClose, 45);
        expect(dashboard.confirmed.vatBalance, 378.0);
        expect(dashboard.provisional.invoiceCount, 3);
      },
    );

    test('un error de la API llega como ApiException', () async {
      final repository = ApiDashboardRepository(
        buildClient((request) async {
          return jsonResponse({
            'ok': false,
            'error': {'code': 'INTERNAL_ERROR', 'message': 'Fallo interno'},
          });
        }, getToken: (refresh) async => 'token'),
      );

      expect(
        repository.getDashboard(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.error.code,
            'code',
            ApiErrorCode.internalError,
          ),
        ),
      );
    });
  });
}
