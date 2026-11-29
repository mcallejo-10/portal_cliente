class AuthException implements Exception {
  const AuthException(this.code, this.message);

  factory AuthException.fromCode(String code) {
    final message = switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' => 'Correo o contraseña incorrectos.',
      'invalid-email' => 'El correo electrónico no es válido.',
      'user-disabled' => 'Esta cuenta está desactivada. Contacta con nosotros.',
      'too-many-requests' =>
        'Demasiados intentos. Inténtalo de nuevo más tarde.',
      'network-request-failed' =>
        'Sin conexión. Revisa tu red e inténtalo de nuevo.',
      _ => 'Algo ha fallado. Inténtalo de nuevo.',
    };
    return AuthException(code, message);
  }

  final String code;
  final String message;

  @override
  String toString() => 'AuthException($code, $message)';
}
