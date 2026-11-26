import 'package:portal_cliente/models/user_model.dart';
import 'package:portal_cliente/repositories/profile_repository.dart';
import 'package:portal_cliente/services/api_client.dart';

class ApiProfileRepository extends ProfileRepository {
  ApiProfileRepository(this._client);

  final ApiClient _client;

  @override
  Future<PortalProfile> getProfile() {
    return _client.post(
      'getProfile',
      fromData: (d) => PortalProfile.fromJson(d as Map<String, dynamic>),
    );
  }

  @override
  Future<PortalProfile> registerClient(String inviteCode) async {
    final result = await _client.post(
      'registerClient',
      data: {'inviteCode': inviteCode},
      fromData: (d) => RegisterClientResult.fromJson(d as Map<String, dynamic>),
    );
    return result.profile;
  }
}
