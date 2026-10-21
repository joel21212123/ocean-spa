// Compone la pantalla de registro y protege el envío en curso.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/adaptive_content.dart';
import '../controllers/ctrl_register.dart';
import '../widgets/register_form.dart';

// Presenta el registro y comunica cuándo debe abrirse la verificación.
class RegisterScreen extends ConsumerWidget {
  // Recibe la navegación que se ejecutará después de crear la cuenta.
  const RegisterScreen({required this.onRegistered, super.key});

  final VoidCallback onRegistered;

  // Distribuye el formulario y evita salir durante la solicitud.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(
      registerControllerProvider.select((state) => state.isLoading),
    );

    return PopScope(
      canPop: !loading,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Crear cuenta'),
          automaticallyImplyLeading: !loading,
        ),
        body: AdaptiveContent(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tu momento de bienestar comienza aquí',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Crea tu cuenta con un correo al que tengas acceso. '
                  'Te enviaremos un enlace para verificarlo.',
                ),
                const SizedBox(height: 28),
                RegisterForm(onRegistered: onRegistered),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
