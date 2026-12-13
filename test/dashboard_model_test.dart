import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:portal_cliente/models/dashboard_model.dart';

/// El ejemplo de respuesta del §5.6 del contrato, tal cual.
const _contractExample = '''
{
  "period": {
    "quarterLabel": "T4 2026",
    "dateFrom": "2026-10-01",
    "dateTo": "2026-12-31",
    "daysToClose": 45,
    "filingDeadline": "2027-01-30",
    "daysToDeadline": 75
  },
  "confirmed": {
    "invoiceCount": 12,
    "nonEurCount": 0,
    "income": 3000.0,
    "expenses": 1200.0,
    "outputVat": 630.0,
    "deductibleVat": 252.0,
    "vatBalance": 378.0,
    "withheldIrpf": 450.0,
    "supplierIrpf": 0.0
  },
  "provisional": {
    "invoiceCount": 3,
    "nonEurCount": 0,
    "income": 0.0,
    "expenses": 300.0,
    "outputVat": 0.0,
    "deductibleVat": 63.0,
    "vatBalance": -63.0,
    "withheldIrpf": 0.0,
    "supplierIrpf": 0.0
  }
}
''';

void main() {
  group('Dashboard.fromJson', () {
    test('lee el ejemplo del contrato', () {
      final json = jsonDecode(_contractExample) as Map<String, dynamic>;
      final dashboard = Dashboard.fromJson(json);

      final period = dashboard.period;
      expect(period.quarterLabel, 'T4 2026');
      expect(period.dateFrom, '2026-10-01');
      expect(period.dateTo, '2026-12-31');
      expect(period.daysToClose, 45);
      expect(period.filingDeadline, '2027-01-30');
      expect(period.daysToDeadline, 75);

      final confirmed = dashboard.confirmed;
      expect(confirmed.invoiceCount, 12);
      expect(confirmed.nonEurCount, 0);
      expect(confirmed.income, 3000.0);
      expect(confirmed.expenses, 1200.0);
      expect(confirmed.outputVat, 630.0);
      expect(confirmed.deductibleVat, 252.0);
      expect(confirmed.vatBalance, 378.0);
      expect(confirmed.withheldIrpf, 450.0);
      expect(confirmed.supplierIrpf, 0.0);

      expect(dashboard.provisional.invoiceCount, 3);
      expect(dashboard.provisional.expenses, 300.0);
    });

    test('un saldo de IVA negativo (a compensar) se lee con su signo', () {
      final json = jsonDecode(_contractExample) as Map<String, dynamic>;

      expect(Dashboard.fromJson(json).provisional.vatBalance, -63.0);
    });

    test('importes enteros (sin .0) se leen como double', () {
      // jsonDecode convierte 3000 en int: así llega a veces del servidor.
      final totals = DashboardTotals.fromJson(
        jsonDecode('{"income": 3000, "vatBalance": -63, "invoiceCount": 2}')
            as Map<String, dynamic>,
      );

      expect(totals.income, 3000.0);
      expect(totals.income, isA<double>());
      expect(totals.vatBalance, -63.0);
      expect(totals.invoiceCount, 2);
    });

    test('contadores con decimales (45.0) se leen como int', () {
      final period = DashboardPeriod.fromJson({
        'daysToClose': 45.0,
        'daysToDeadline': 75.0,
      });

      expect(period.daysToClose, 45);
      expect(period.daysToDeadline, 75);
    });

    test('un JSON vacío no rompe: todo queda a cero o vacío', () {
      final dashboard = Dashboard.fromJson({});

      expect(dashboard.period.quarterLabel, '');
      expect(dashboard.period.daysToClose, 0);
      expect(dashboard.confirmed.invoiceCount, 0);
      expect(dashboard.confirmed.vatBalance, 0.0);
      expect(dashboard.provisional.expenses, 0.0);
    });
  });
}
