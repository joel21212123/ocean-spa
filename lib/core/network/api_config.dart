// Centraliza las direcciones y el tiempo de espera del backend.
abstract final class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://ocean-api-u5lr.onrender.com',
  );

  // Contempla el arranque de Render después de inactividad.
  static const Duration timeout = Duration(seconds: 90);

  // Valida la dirección antes de enviar información de la sesión.
  static Uri _endpoint(String path) {
    final base = Uri.parse(baseUrl);

    if (base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      throw StateError('Configura una dirección HTTPS válida para la API.');
    }

    return base.resolve(path);
  }

  static Uri get healthUri => _endpoint('/health');

  static Uri get sessionUri => _endpoint('/auth/session');
}
