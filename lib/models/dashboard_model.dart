// Modelos de getDashboard (§5.6 del contrato). Las cifras son orientativas:
// la app las muestra tal como llegan, sin calcular nada.

/// El trimestre actual y sus plazos. Las fechas van como String ISO 8601,
/// igual que en el resto de modelos; la pantalla las convierte si lo necesita.
class DashboardPeriod {
  const DashboardPeriod({
    required this.quarterLabel,
    required this.dateFrom,
    required this.dateTo,
    required this.daysToClose,
    required this.filingDeadline,
    required this.daysToDeadline,
  });

  final String quarterLabel;
  final String dateFrom;
  final String dateTo;
  final int daysToClose;
  final String filingDeadline;
  final int daysToDeadline;

  factory DashboardPeriod.fromJson(Map<String, dynamic> json) {
    return DashboardPeriod(
      quarterLabel: json['quarterLabel'] as String? ?? '',
      dateFrom: json['dateFrom'] as String? ?? '',
      dateTo: json['dateTo'] as String? ?? '',
      // `as num?`: el JSON puede traer 45 o 45.0.
      daysToClose: (json['daysToClose'] as num?)?.toInt() ?? 0,
      filingDeadline: json['filingDeadline'] as String? ?? '',
      daysToDeadline: (json['daysToDeadline'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Totales de un bloque de facturas. Se usa dos veces: para las confirmadas
/// (revisadas por la gestoría) y para las provisionales (pendientes).
class DashboardTotals {
  const DashboardTotals({
    required this.invoiceCount,
    required this.nonEurCount,
    required this.income,
    required this.expenses,
    required this.outputVat,
    required this.deductibleVat,
    required this.vatBalance,
    required this.withheldIrpf,
    required this.supplierIrpf,
  });

  final int invoiceCount;

  /// Facturas en otra divisa: se cuentan, pero no se suman a los importes.
  final int nonEurCount;

  /// Bases imponibles (sin IVA) de las emitidas.
  final double income;

  /// Bases imponibles de las recibidas y los tickets.
  final double expenses;

  /// IVA repercutido (el que se cobra en las emitidas).
  final double outputVat;

  /// IVA soportado (el que se paga en recibidas y tickets).
  final double deductibleVat;

  /// outputVat − deductibleVat. Positivo: a ingresar; negativo: a compensar.
  final double vatBalance;

  /// IRPF que los clientes han retenido en las facturas emitidas.
  final double withheldIrpf;

  /// IRPF retenido a proveedores en las facturas recibidas.
  final double supplierIrpf;

  factory DashboardTotals.fromJson(Map<String, dynamic> json) {
    // `as num?`: si el servidor manda 3000 sin decimales, Dart lo lee como
    // int y `as double?` fallaría. num acepta los dos.
    double amount(String key) => (json[key] as num?)?.toDouble() ?? 0;

    return DashboardTotals(
      invoiceCount: (json['invoiceCount'] as num?)?.toInt() ?? 0,
      nonEurCount: (json['nonEurCount'] as num?)?.toInt() ?? 0,
      income: amount('income'),
      expenses: amount('expenses'),
      outputVat: amount('outputVat'),
      deductibleVat: amount('deductibleVat'),
      vatBalance: amount('vatBalance'),
      withheldIrpf: amount('withheldIrpf'),
      supplierIrpf: amount('supplierIrpf'),
    );
  }
}

/// Respuesta completa de getDashboard.
class Dashboard {
  const Dashboard({
    required this.period,
    required this.confirmed,
    required this.provisional,
  });

  final DashboardPeriod period;
  final DashboardTotals confirmed;
  final DashboardTotals provisional;

  factory Dashboard.fromJson(Map<String, dynamic> json) {
    return Dashboard(
      period: DashboardPeriod.fromJson(
        json['period'] as Map<String, dynamic>? ?? const {},
      ),
      confirmed: DashboardTotals.fromJson(
        json['confirmed'] as Map<String, dynamic>? ?? const {},
      ),
      provisional: DashboardTotals.fromJson(
        json['provisional'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}
