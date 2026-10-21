// Gestiona las dependencias y el estado de comprobación de la API.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'health_service.dart';

// Proporciona el cliente HTTP y libera sus recursos al cerrar el contenedor.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

// Proporciona el servicio que consulta la disponibilidad del backend.
final healthServiceProvider = Provider<HealthService>((ref) {
  return HealthService(ref.watch(httpClientProvider));
});

// Expone el estado y las acciones de comprobación a la interfaz.
final apiConnectionProvider =
    NotifierProvider<CtrlApiConnection, AsyncValue<bool>>(
      CtrlApiConnection.new,
    );

// Coordina la consulta sin contener componentes visuales.
class CtrlApiConnection extends Notifier<AsyncValue<bool>> {
  // Indica que todavía no se ha realizado una comprobación.
  @override
  AsyncValue<bool> build() => const AsyncData(false);

  // Comprueba la API y permite reintentar después de finalizar.
  Future<void> checkConnection() async {
    if (state.isLoading) {
      return;
    }

    state = const AsyncLoading();

    try {
      await ref.read(healthServiceProvider).check();

      if (!ref.mounted) {
        return;
      }

      state = const AsyncData(true);
    } catch (error, stackTrace) {
      if (!ref.mounted) {
        return;
      }

      state = AsyncError(error, stackTrace);
    }
  }
}
