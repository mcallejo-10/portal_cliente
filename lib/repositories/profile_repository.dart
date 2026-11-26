import 'package:portal_cliente/models/user_model.dart';

abstract class ProfileRepository {
  Future<PortalProfile> getProfile();
  Future<PortalProfile> registerClient(String inviteCode);
}
