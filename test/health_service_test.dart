// Verifica la conexión HTTP y el manejo de respuestas incorrectas.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ocean_spa/core/network/api_config.dart';
import 'package:ocean_spa/core/network/health_service.dart';

// Reúne las pruebas del servicio de disponibilidad.
void main() {
  // Comprueba la solicitud y acepta una respuesta válida.
  test('Consulta por HTTPS y reconoce Ocean', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url, ApiConfig.healthUri);
      expect(request.url.scheme, 'https');
      expect(request.headers['Accept'], 'application/json');
      return http.Response('{"status":"ok","service":"ocean-api"}', 200);
    });
    addTearDown(client.close);

    await expectLater(HealthService(client).check(), completes);
  });

  final invalidResponses = <String, http.Response>{
    'Rechaza un error HTTP aunque el cuerpo diga ok': http.Response(
      '{"status":"ok","service":"ocean-api"}',
      503,
    ),
    'Rechaza contenido que no es JSON': http.Response(
      '<html>Cargando</html>',
      200,
    ),
    'Rechaza otro servicio': http.Response(
      '{"status":"ok","service":"otro"}',
      200,
    ),
    'Rechaza un estado no saludable': http.Response(
      '{"status":"error","service":"ocean-api"}',
      200,
    ),
    'Rechaza una respuesta sin campos': http.Response('{}', 200),
    'Rechaza una lista en lugar de un objeto': http.Response('[]', 200),
  };

  for (final scenario in invalidResponses.entries) {
    // Comprueba que una respuesta incorrecta nunca cuenta como éxito.
    test(scenario.key, () async {
      final client = MockClient((request) async => scenario.value);
      addTearDown(client.close);

      await expectLater(
        HealthService(client).check(),
        throwsA(isA<HealthException>()),
      );
    });
  }

  // Comprueba que un fallo de transporte se convierte en un error legible.
  test('Maneja un fallo de conexión', () async {
    final client = MockClient((request) async {
      throw http.ClientException('Fallo de transporte de prueba');
    });
    addTearDown(client.close);

    await expectLater(
      HealthService(client).check(),
      throwsA(
        isA<HealthException>().having(
          (error) => error.message,
          'mensaje',
          contains('Revisa tu conexión'),
        ),
      ),
    );
  });

  // Comprueba que una solicitud sin respuesta tiene un límite de espera.
  test('Interrumpe la espera cuando el servidor no responde', () async {
    final pending = Completer<http.Response>();
    final client = MockClient((request) => pending.future);
    addTearDown(client.close);

    final service = HealthService(
      client,
      timeout: const Duration(milliseconds: 10),
    );

    await expectLater(
      service.check(),
      throwsA(
        isA<HealthException>().having(
          (error) => error.message,
          'mensaje',
          contains('tardando demasiado'),
        ),
      ),
    );

    pending.complete(
      http.Response('{"status":"ok","service":"ocean-api"}', 200),
    );
  });
}
