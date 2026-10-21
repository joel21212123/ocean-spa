// Permite comprobar la conexión real durante el desarrollo.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ctrl_api_connection.dart';
import '../health_service.dart';

// Presenta el resultado de la consulta sin gestionar la autenticación.
class ApiConnectionCheck extends ConsumerWidget {
  // Crea el control de diagnóstico de conexión.
  const ApiConnectionCheck({super.key});

  // Muestra el estado actual y permite comprobar o reintentar.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connection = ref.watch(apiConnectionProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Prueba de conexión',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            connection.when(
              // Comunica el resultado de la última comprobación.
              data: (checked) => Text(
                checked
                    ? 'El servidor respondió correctamente.'
                    : 'Todavía no se ha comprobado la conexión.',
              ),
              // Informa de la espera sin impedir usar el resto de la pantalla.
              loading: () => const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LinearProgressIndicator(),
                  SizedBox(height: 8),
                  Text(
                    'Conectando. El primer intento puede tardar '
                    'mientras el servidor se inicia.',
                  ),
                ],
              ),
              // Presenta un mensaje seguro cuando la consulta falla.
              error: (error, stackTrace) => Text(
                error is HealthException
                    ? error.message
                    : 'No se pudo completar la comprobación.',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: connection.isLoading
                  ? null
                  // Solicita la comprobación al controlador.
                  : () {
                      ref
                          .read(apiConnectionProvider.notifier)
                          .checkConnection();
                    },
              child: Text(
                connection.hasError ? 'Reintentar' : 'Comprobar conexión',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
