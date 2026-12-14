import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/api_response.dart';
import 'package:portal_cliente/models/dashboard_model.dart';
import 'package:portal_cliente/providers/dashboard_provider.dart';
import 'package:portal_cliente/repositories/dashboard_repository.dart';
import 'package:portal_cliente/services/api_exception.dart';

Dashboard _dashboard(String quarterLabel) => Dashboard.fromJson({
  'period': {'quarterLabel': quarterLabel},
  'confirmed': {'invoiceCount': 12, 'vatBalance': 378.0},
});

/// Repository falso: devuelve [next], o lanza un error de red si [fail].
/// Si se pone [gate], la respuesta espera a que se complete (petición lenta).
class FakeDashboardRepository implements DashboardRepository {
  Dashboard next = _dashboard('T4 2026');
  bool fail = false;
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<Dashboard> getDashboard() async {
    calls++;
    // Se copian antes de esperar: cada llamada responde con lo que había
    // cuando se hizo, aunque el test cambie los valores mientras tanto.
    final answer = next;
    final shouldFail = fail;
    final wait = gate;
    await wait?.future;
    if (shouldFail) {
      throw ApiException(
        'Sin conexión',
        const ApiError(code: ApiErrorCode.networkError, message: 'x'),
      );
    }
    return answer;
  }
}

void main() {
  late FakeDashboardRepository repository;
  late DashboardProvider provider;

  setUp(() {
    repository = FakeDashboardRepository();
    provider = DashboardProvider(repository);
  });

  test('empieza cargando y sin datos', () {
    expect(provider.state, DashboardState.loading);
    expect(provider.dashboard, isNull);
    expect(provider.errorMessage, isNull);
  });

  test('load bien: pasa a loaded con los datos', () async {
    await provider.load();

    expect(provider.state, DashboardState.loaded);
    expect(provider.dashboard?.period.quarterLabel, 'T4 2026');
    expect(provider.errorMessage, isNull);
  });

  test('load avisa a la pantalla al empezar y al terminar', () async {
    final states = <DashboardState>[];
    provider.addListener(() => states.add(provider.state));

    await provider.load();

    expect(states, [DashboardState.loading, DashboardState.loaded]);
  });

  test('load con error: pasa a error con el mensaje de la API', () async {
    repository.fail = true;

    await provider.load();

    expect(provider.state, DashboardState.error);
    // El mensaje de la excepción, no su toString() ("ApiException(...)").
    expect(provider.errorMessage, 'Sin conexión');
  });

  test('reintentar tras un error limpia el mensaje', () async {
    repository.fail = true;
    await provider.load();

    repository.fail = false;
    await provider.load();

    expect(provider.state, DashboardState.loaded);
    expect(provider.errorMessage, isNull);
  });

  test('refresh no muestra el indicador de carga', () async {
    await provider.load();
    final states = <DashboardState>[];
    provider.addListener(() => states.add(provider.state));

    await provider.refresh();

    expect(states, [DashboardState.loaded]);
  });

  test('refresh bien: actualiza los datos', () async {
    await provider.load();
    repository.next = _dashboard('T1 2027');

    await provider.refresh();

    expect(provider.dashboard?.period.quarterLabel, 'T1 2027');
  });

  test('refresh con error: se quedan las tarjetas que ya se veían', () async {
    await provider.load();
    repository.fail = true;

    await provider.refresh();

    expect(provider.state, DashboardState.loaded);
    expect(provider.dashboard?.period.quarterLabel, 'T4 2026');
  });

  test('una respuesta vieja que llega tarde se descarta', () async {
    // load() lento con el trimestre viejo...
    final slowGate = Completer<void>();
    repository.next = _dashboard('VIEJO');
    repository.gate = slowGate;
    final slowLoad = provider.load();

    // ...y mientras tanto, un refresh() rápido con el nuevo.
    repository.next = _dashboard('NUEVO');
    repository.gate = null;
    await provider.refresh();
    expect(provider.dashboard?.period.quarterLabel, 'NUEVO');

    // Ahora llega la respuesta del load(): no debe pisar a la nueva.
    slowGate.complete();
    await slowLoad;

    expect(provider.dashboard?.period.quarterLabel, 'NUEVO');
    expect(provider.state, DashboardState.loaded);
  });

  test('clear vacía los datos y vuelve a loading', () async {
    await provider.load();

    provider.clear();

    expect(provider.state, DashboardState.loading);
    expect(provider.dashboard, isNull);
    expect(provider.errorMessage, isNull);
  });

  test('una respuesta que llega después de clear se descarta', () async {
    // El cliente anterior tenía una carga en marcha al cerrar sesión...
    final gate = Completer<void>();
    repository.next = _dashboard('ANTERIOR');
    repository.gate = gate;
    final slowLoad = provider.load();

    provider.clear();
    gate.complete();
    await slowLoad;

    // ...y sus cifras no deben aparecer.
    expect(provider.dashboard, isNull);
    expect(provider.state, DashboardState.loading);
  });
}
