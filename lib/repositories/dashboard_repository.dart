import 'package:portal_cliente/models/dashboard_model.dart';

abstract class DashboardRepository {
  /// Resumen orientativo del trimestre actual y sus totales de facturas.
  /// Puede lanzar ApiException o AuthException.
  Future<Dashboard> getDashboard();
}
