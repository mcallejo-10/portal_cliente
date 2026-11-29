abstract class AuthRepository {
  AuthUser? get currentUser;

  Future<AuthUser> signIn(String email, String password);
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);

  Future<String?> getIdToken({bool forceRefresh = false});
}

class AuthUser {
  const AuthUser({required this.email, required this.emailVerified});
  final String email;
  final bool emailVerified;
}
