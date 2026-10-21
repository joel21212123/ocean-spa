// Coordina la comprobación del correo y sus acciones de recuperación.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'ctrl_register.dart';

// Describe el resultado de las acciones de verificación.
enum EmailVerificationStatus {
  pending,
  emailSent,
  verified,
  cooldown,
  signedOut,
}

// Conserva las acciones de verificación separadas de la pantalla.
final verifyEmailControllerProvider =
    NotifierProvider<CtrlVerifyEmail, AsyncValue<EmailVerificationStatus>>(
      CtrlVerifyEmail.new,
    );

// Gestiona la verificación sin conceder permisos de acceso al backend.
class CtrlVerifyEmail extends Notifier<AsyncValue<EmailVerificationStatus>> {
  DateTime? _nextResendAt;

  // Inicia la espera de reenvío y representa un correo pendiente.
  @override
  AsyncValue<EmailVerificationStatus> build() {
    _nextResendAt = DateTime.now().add(const Duration(seconds: 60));
    return const AsyncData(EmailVerificationStatus.pending);
  }

  // Consulta Firebase para comprobar si el usuario verificó su correo.
  Future<void> checkVerification() async {
    if (state.isLoading) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();

    try {
      final verified = await service.refreshEmailVerification();

      if (!ref.mounted) {
        return;
      }

      state = AsyncData(
        verified
            ? EmailVerificationStatus.verified
            : EmailVerificationStatus.pending,
      );
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError(error, stackTrace);
      }
    }
  }

  // Solicita otro correo respetando una espera local entre intentos.
  Future<void> resendEmail() async {
    if (state.isLoading ||
        state.asData?.value == EmailVerificationStatus.verified) {
      return;
    }

    final now = DateTime.now();
    final nextResendAt = _nextResendAt;

    if (nextResendAt != null && now.isBefore(nextResendAt)) {
      state = const AsyncData(EmailVerificationStatus.cooldown);
      return;
    }

    final service = ref.read(authServiceProvider);
    _nextResendAt = now.add(const Duration(seconds: 60));
    state = const AsyncLoading();

    try {
      await service.sendVerificationEmail();

      if (ref.mounted) {
        state = const AsyncData(EmailVerificationStatus.emailSent);
      }
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError(error, stackTrace);
      }
    }
  }

  // Cierra la sesión y permite iniciar un registro nuevo.
  Future<void> signOut() async {
    if (state.isLoading) {
      return;
    }

    final service = ref.read(authServiceProvider);
    state = const AsyncLoading();

    try {
      await service.signOut();

      if (!ref.mounted) {
        return;
      }

      ref.invalidate(registerControllerProvider);
      state = const AsyncData(EmailVerificationStatus.signedOut);
    } catch (error, stackTrace) {
      if (ref.mounted) {
        state = AsyncError(error, stackTrace);
      }
    }
  }
}
