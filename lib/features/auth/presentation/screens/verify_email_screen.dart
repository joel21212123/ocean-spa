// Presenta las acciones y los resultados de verificación del correo.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/adaptive_content.dart';
import '../controllers/ctrl_register.dart';
import '../controllers/ctrl_verify_email.dart';

// Permite verificar el correo antes de continuar al inicio.
class VerifyEmailScreen extends ConsumerWidget {
  const VerifyEmailScreen({
    required this.onSignedOut,
    required this.onVerified,
    super.key,
  });

  final VoidCallback onSignedOut;
  final VoidCallback onVerified;

  // Traduce el resultado de la verificación a un mensaje.
  String _statusMessage(
    EmailVerificationStatus status,
    bool initialDeliveryFailed,
  ) {
    return switch (status) {
      EmailVerificationStatus.pending =>
        initialDeliveryFailed
            ? 'Tu cuenta está creada, pero no pudimos enviar el correo. '
                  'Espera un minuto y pulsa Reenviar correo.'
            : 'Abre el enlace de verificación en tu correo y después '
                  'pulsa Ya verifiqué mi correo. '
                  'Si ya lo hiciste, todavía no hemos confirmado el cambio.',
      EmailVerificationStatus.emailSent =>
        'Solicitamos otro correo de verificación. '
            'Revisa también la carpeta de spam.',
      EmailVerificationStatus.verified =>
        'Tu correo está verificado. Estamos abriendo el inicio.',
      EmailVerificationStatus.cooldown =>
        'Espera un minuto desde el último intento antes de reenviar.',
      EmailVerificationStatus.signedOut => 'Sesión cerrada.',
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(verifyEmailControllerProvider);
    final controller = ref.read(verifyEmailControllerProvider.notifier);
    final email = ref.read(authServiceProvider).currentEmail;
    final registration = ref.watch(registerControllerProvider);

    final initialDeliveryFailed =
        registration.asData?.value == VerificationDelivery.failed;
    final verified = state.asData?.value == EmailVerificationStatus.verified;

    // Cambia de pantalla cuando termina la operación correspondiente.
    ref.listen(verifyEmailControllerProvider, (previous, next) {
      final previousStatus = previous?.asData?.value;
      final nextStatus = next.asData?.value;

      if (previousStatus == nextStatus) {
        return;
      }

      if (nextStatus == EmailVerificationStatus.signedOut) {
        onSignedOut();
      } else if (nextStatus == EmailVerificationStatus.verified) {
        onVerified();
      }
    });

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Verifica tu correo'),
          automaticallyImplyLeading: false,
        ),
        body: AdaptiveContent(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  verified ? 'Correo verificado' : 'Revisa tu bandeja',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(email ?? 'No hay un correo disponible en esta sesión.'),
                const SizedBox(height: 24),
                Semantics(
                  liveRegion: true,
                  child: state.when(
                    data: (status) =>
                        Text(_statusMessage(status, initialDeliveryFailed)),
                    loading: () => const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(),
                        SizedBox(height: 12),
                        Text('Procesando tu solicitud…'),
                      ],
                    ),
                    error: (error, stackTrace) => const Text(
                      'No pudimos completar la solicitud. '
                      'Comprueba tu conexión e inténtalo nuevamente. '
                      'Si has hecho varios intentos, espera unos minutos.',
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: state.isLoading || verified
                      ? null
                      : controller.checkVerification,
                  child: const Text('Ya verifiqué mi correo'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: state.isLoading || verified
                      ? null
                      : controller.resendEmail,
                  child: const Text('Reenviar correo'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: state.isLoading ? null : controller.signOut,
                  child: const Text('Cerrar sesión y usar otra cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
