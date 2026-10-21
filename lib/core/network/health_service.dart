// Consulta la disponibilidad de la API sin depender de la interfaz.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_config.dart';

// Representa un fallo al comprobar la disponibilidad del servidor.
class HealthException implements Exception {
  // Conserva un mensaje que puede mostrarse al usuario.
  const HealthException(this.message);

  final String message;

  // Describe el fallo sin exponer detalles internos del servidor.
  @override
  String toString() => message;
}

// Comprueba que el servidor responde con el contrato esperado.
class HealthService {
  // Recibe el cliente cuya creación y cierre gestiona el proveedor.
  const HealthService(this._client, {this.timeout = ApiConfig.timeout});

  final http.Client _client;
  final Duration timeout;

  // Valida la respuesta del servidor o comunica un fallo específico.
  Future<void> check() async {
    try {
      final response = await _client
          .get(ApiConfig.healthUri, headers: {'Accept': 'application/json'})
          .timeout(timeout);

      if (response.statusCode != 200) {
        throw const HealthException(
          'El servicio no está disponible. Inténtalo nuevamente.',
        );
      }

      final Object? data = jsonDecode(utf8.decode(response.bodyBytes));

      if (data is! Map<String, dynamic> ||
          data['status'] != 'ok' ||
          data['service'] != 'ocean-api') {
        throw const HealthException(
          'No se pudo validar la respuesta del servicio.',
        );
      }
    } on TimeoutException {
      throw const HealthException(
        'El servicio está tardando demasiado. Inténtalo nuevamente.',
      );
    } on http.ClientException {
      throw const HealthException(
        'No se pudo conectar. Revisa tu conexión e inténtalo nuevamente.',
      );
    } on FormatException {
      throw const HealthException(
        'El servicio devolvió una respuesta que no se pudo interpretar.',
      );
    }
  }
}
