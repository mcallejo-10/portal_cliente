import 'package:portal_cliente/models/dashboard_model.dart';
import 'package:portal_cliente/repositories/dashboard_repository.dart';
import 'package:portal_cliente/services/api_client.dart';

class ApiDashboardRepository extends DashboardRepository {
  ApiDashboardRepository(this._client);

  final ApiClient _client;

  @override
  Future<Dashboard> getDashboard() {
    return _client.post(
      'getDashboard',
      data: {},
      fromData: (d) => Dashboard.fromJson(d as Map<String, dynamic>),
    );
  }
}
