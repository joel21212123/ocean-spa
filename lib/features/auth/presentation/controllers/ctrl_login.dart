// Coordina el inicio de sesión y la comprobación del correo.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ctrl_register.dart';

// Indica qué paso corresponde después de autenticar las credenciales.
enum LoginDestination { verifyEmail, home }

// Expone el estado del acceso para que el formulario pueda observarlo.
final loginControllerProvider =
    NotifierProvider<CtrlLogin, AsyncValue<LoginDestination?>>(CtrlLogin.new);

// Gestiona el acceso sin contener widgets ni animaciones.
class CtrlLogin extends Notifier<AsyncValue<LoginDestination?>> {
  // Comienza sin una solicitud pendiente ni un destino seleccionado.
  @override
  AsyncValue<LoginDestination?> build() {
    return const AsyncData(null);
  }

  // Autentica y consulta la verificación evitando envíos simultáneos.
  Future<void> signIn({required String email, required String password}) async {
    if (state.isLoading) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();

    try {
      await service.signIn(email: email, password: password);

      if (!ref.mounted) {
        return;
      }

      final verified = await service.refreshEmailVerification();

      if (!ref.mounted) {
        return;
      }

      state = AsyncData(
        verified ? LoginDestination.home : LoginDestination.verifyEmail,
      );
    } catch (error, stackTrace) {
      if (!ref.mounted) {
        return;
      }

      state = AsyncError(error, stackTrace);
    }
  }
}
