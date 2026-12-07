// Coordina el registro y el envío de verificación sin contener interfaz.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/services/auth_service.dart';

// Expresa el resultado del envío después de crear la cuenta.
enum VerificationDelivery { sent, failed }

// Proporciona el servicio real y permite sustituirlo en las pruebas.
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(FirebaseAuth.instance);
});

// Conserva el estado del registro para comunicarlo a la pantalla.
final registerControllerProvider =
    NotifierProvider<CtrlRegister, AsyncValue<VerificationDelivery?>>(
      CtrlRegister.new,
    );

// Gestiona el registro y permite reintentar únicamente el correo.
class CtrlRegister extends Notifier<AsyncValue<VerificationDelivery?>> {
  // Representa un formulario que todavía no ha enviado una solicitud.
  @override
  AsyncValue<VerificationDelivery?> build() {
    return const AsyncData(null);
  }

  // Crea la cuenta una sola vez y después solicita su verificación.
  Future<void> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    if (state.isLoading || state.asData?.value != null) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();

    try {
      await service.register(email: email, password: password);
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError(error, stackTrace);
      }
      return;
    }

    if (!ref.mounted) {
      return;
    }

    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty && name.runes.length <= 100) {
      try { await service.setDisplayName(name); } catch (_) {
        // La cuenta ya existe: el nombre se puede completar en Mi perfil.
      }
    }
    if (!ref.mounted) return;
    await _sendVerification(service);
  }

  // Reintenta el envío fallido sin volver a registrar al usuario.
  Future<void> retryVerification() async {
    if (state.isLoading || state.asData?.value != VerificationDelivery.failed) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();
    await _sendVerification(service);
  }

  // Conserva el registro exitoso aunque falle la solicitud del correo.
  Future<void> _sendVerification(AuthService service) async {
    try {
      await service.sendVerificationEmail();

      if (ref.mounted) {
        state = const AsyncData(VerificationDelivery.sent);
      }
    } catch (_) {
      if (ref.mounted) {
        state = const AsyncData(VerificationDelivery.failed);
      }
    }
  }
}
