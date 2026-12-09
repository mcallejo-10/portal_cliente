import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/services/api_exception.dart';

import 'test_helpers.dart';

PingResult _parsePing(Object? d) =>
    PingResult.fromJson(d as Map<String, dynamic>);

Map<String, dynamic> _okPing() => {
  'ok': true,
  'data': {'pong': true, 'version': '1', 'serverTime': 'x'},
};

Map<String, dynamic> _error(String code) => {
  'ok': false,
  'error': {'code': code, 'message': 'mensaje de $code'},
};

void main() {
  group('ApiClient', () {
    test('devuelve los datos cuando ok es true', () async {
      final client = buildClient((request) async => jsonResponse(_okPing()));

      final ping = await client.post('ping', auth: false, fromData: _parsePing);

      expect(ping.pong, true);
      expect(ping.version, '1');
    });

    test(
      'envía el envoltorio del contrato (action, apiVersion, data)',
      () async {
        late Map<String, dynamic> sent;
        final client = buildClient((request) async {
          sent = jsonDecode(request.body) as Map<String, dynamic>;
          return jsonResponse(_okPing());
        });

        await client.post(
          'ping',
          auth: false,
          data: {'x': 1},
          fromData: _parsePing,
        );

        expect(sent['action'], 'ping');
        expect(sent['apiVersion'], '1');
        expect(sent['data'], {'x': 1});
        expect(sent.containsKey('idToken'), false);
      },
    );

    test('con auth envía el idToken', () async {
      late Map<String, dynamic> sent;
      final client = buildClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(_okPing());
      }, getToken: (refresh) async => 'token-123');

      await client.post('getProfile', fromData: _parsePing);

      expect(sent['idToken'], 'token-123');
    });

    test(
      'con auth y sin token lanza authRequired sin llamar a la red',
      () async {
        var calls = 0;
        final client = buildClient((request) async {
          calls++;
          return jsonResponse(_okPing());
        }, getToken: (refresh) async => null);

        await expectLater(
          client.post('getProfile', fromData: _parsePing),
          throwsA(
            isA<ApiException>().having(
              (e) => e.error.code,
              'code',
              ApiErrorCode.authRequired,
            ),
          ),
        );
        expect(calls, 0);
      },
    );

    test('el timeout se puede ampliar por llamada', () async {
      // La respuesta tarda 150 ms: con 50 ms vence, con 1 s no.
      final client = buildClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        return jsonResponse(_okPing());
      });

      await expectLater(
        client.post(
          'ping',
          auth: false,
          timeout: const Duration(milliseconds: 50),
          fromData: _parsePing,
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.error.code,
            'code',
            ApiErrorCode.timeout,
          ),
        ),
      );

      final ok = await client.post(
        'ping',
        auth: false,
        timeout: const Duration(seconds: 1),
        fromData: _parsePing,
      );
      expect(ok.pong, true);
    });

    test('ok: false lanza ApiException con el código de la API', () async {
      final client = buildClient(
        (request) async => jsonResponse(_error('FORBIDDEN')),
      );

      await expectLater(
        client.post('ping', auth: false, fromData: _parsePing),
        throwsA(
          isA<ApiException>()
              .having((e) => e.error.code, 'code', ApiErrorCode.forbidden)
              .having((e) => e.message, 'message', 'mensaje de FORBIDDEN'),
        ),
      );
    });

    test('sigue el 302 con un GET (nunca repite el POST)', () async {
      final methods = <String>[];
      final client = buildClient((request) async {
        methods.add(request.method);
        if (request.url.path == '/exec') {
          return http.Response(
            '',
            302,
            headers: {'location': 'https://test.local/final'},
          );
        }
        return jsonResponse(_okPing());
      });

      final ping = await client.post('ping', auth: false, fromData: _parsePing);

      expect(ping.pong, true);
      expect(methods, ['POST', 'GET']);
    });

    test('302 sin cabecera location lanza ApiException', () async {
      final client = buildClient((request) async => http.Response('', 302));

      await expectLater(
        client.post('ping', auth: false, fromData: _parsePing),
        throwsA(isA<ApiException>()),
      );
    });

    test('sin red lanza networkError', () async {
      final client = buildClient(
        (request) async => throw const SocketException('sin red'),
      );

      await expectLater(
        client.post('ping', auth: false, fromData: _parsePing),
        throwsA(
          isA<ApiException>().having(
            (e) => e.error.code,
            'code',
            ApiErrorCode.networkError,
          ),
        ),
      );
    });

    test('una respuesta que no es JSON lanza ApiException', () async {
      final client = buildClient(
        (request) async => http.Response('<html>error</html>', 200),
      );

      await expectLater(
        client.post('ping', auth: false, fromData: _parsePing),
        throwsA(isA<ApiException>()),
      );
    });

    group('reintento de token', () {
      for (final code in ['AUTH_EXPIRED', 'AUTH_INVALID']) {
        test('$code: repite una vez con un token renovado', () async {
          final refreshCalls = <bool>[];
          var requests = 0;
          final client = buildClient(
            (request) async {
              requests++;
              return requests == 1
                  ? jsonResponse(_error(code))
                  : jsonResponse(_okPing());
            },
            getToken: (refresh) async {
              refreshCalls.add(refresh);
              return 'token';
            },
          );

          final ping = await client.post('getProfile', fromData: _parsePing);

          expect(ping.pong, true);
          expect(requests, 2);
          expect(refreshCalls, [false, true]);
        });
      }

      test('si el segundo intento también falla, no reintenta más', () async {
        var requests = 0;
        final client = buildClient((request) async {
          requests++;
          return jsonResponse(_error('AUTH_EXPIRED'));
        }, getToken: (refresh) async => 'token');

        await expectLater(
          client.post('getProfile', fromData: _parsePing),
          throwsA(
            isA<ApiException>().having(
              (e) => e.error.code,
              'code',
              ApiErrorCode.authExpired,
            ),
          ),
        );
        expect(requests, 2);
      });

      test('RATE_LIMITED no se reintenta', () async {
        var requests = 0;
        final client = buildClient((request) async {
          requests++;
          return jsonResponse(_error('RATE_LIMITED'));
        }, getToken: (refresh) async => 'token');

        await expectLater(
          client.post('getProfile', fromData: _parsePing),
          throwsA(isA<ApiException>()),
        );
        expect(requests, 1);
      });

      test(
        'sin auth no se reintenta aunque el código sea AUTH_EXPIRED',
        () async {
          var requests = 0;
          final client = buildClient((request) async {
            requests++;
            return jsonResponse(_error('AUTH_EXPIRED'));
          });

          await expectLater(
            client.post('ping', auth: false, fromData: _parsePing),
            throwsA(isA<ApiException>()),
          );
          expect(requests, 1);
        },
      );
    });
  });
}
