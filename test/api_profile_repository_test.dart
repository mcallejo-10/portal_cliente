import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/repositories/api_profile_repository.dart';

import 'test_helpers.dart';

// JSON de ejemplo tomado de docs/API_CONTRACT.md (§4.2 y §4.3).
const _profileJson = {
  'email': 'cliente@example.com',
  'role': 'CLIENTE',
  'client': {
    'nif': 'B12345678',
    'name': 'Cliente SL',
    'status': 'ACTIVO',
    'address': 'Calle Ejemplo 1',
  },
  'managerEmail': 'gestor@example.com',
  'memberSince': '2026-01-01T09:00:00+01:00',
  'lastLoginAt': '2026-11-10T09:00:00+01:00',
};

void main() {
  group('ApiProfileRepository', () {
    test('getProfile pide la acción getProfile y mapea el perfil', () async {
      late Map<String, dynamic> sent;
      final repository = ApiProfileRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({'ok': true, 'data': _profileJson});
        }, getToken: (refresh) async => 'token'),
      );

      final profile = await repository.getProfile();

      expect(sent['action'], 'getProfile');
      expect(profile.email, 'cliente@example.com');
      expect(profile.role, UserRole.cliente);
      expect(profile.client.nif, 'B12345678');
      expect(profile.client.name, 'Cliente SL');
      expect(profile.client.status, ClientStatus.activo);
      expect(profile.managerEmail, 'gestor@example.com');
    });

    test('registerClient envía inviteCode y devuelve el perfil', () async {
      late Map<String, dynamic> sent;
      final repository = ApiProfileRepository(
        buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse({
            'ok': true,
            'data': {'registered': true, 'profile': _profileJson},
          });
        }, getToken: (refresh) async => 'token'),
      );

      final profile = await repository.registerClient('codigo-abc');

      expect(sent['action'], 'registerClient');
      expect(sent['data'], {'inviteCode': 'codigo-abc'});
      // Si se parseara mal el envoltorio, el perfil saldría vacío.
      expect(profile.client.nif, 'B12345678');
      expect(profile.email, 'cliente@example.com');
    });

    test('un estado de cliente desconocido no rompe el mapeo', () async {
      final repository = ApiProfileRepository(
        buildClient((request) async {
          final json = {
            ..._profileJson,
            'client': {..._profileJson['client'] as Map, 'status': 'OTRO'},
          };
          return jsonResponse({'ok': true, 'data': json});
        }, getToken: (refresh) async => 'token'),
      );

      final profile = await repository.getProfile();

      expect(profile.client.status, ClientStatus.unknown);
    });
  });
}
