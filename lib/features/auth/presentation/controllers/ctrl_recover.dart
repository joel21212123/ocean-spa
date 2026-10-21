// Coordina la recuperación de contraseña sin depender de la interfaz.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ctrl_register.dart';

// Conserva el estado de la solicitud de recuperación.
final recoverControllerProvider =
    NotifierProvider<CtrlRecover, AsyncValue<bool>>(CtrlRecover.new);

// Evita solicitudes simultáneas y comunica el resultado a la pantalla.
class CtrlRecover extends Notifier<AsyncValue<bool>> {
  // Comienza sin una solicitud completada.
  @override
  AsyncValue<bool> build() {
    return const AsyncData(false);
  }

  // Solicita el correo una vez y permite reintentar cuando ocurre un error.
  Future<void> send({required String email}) async {
    if (state.isLoading || state.asData?.value == true) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();

    try {
      await service.sendPasswordReset(email: email);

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
