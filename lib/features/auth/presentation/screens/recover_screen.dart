// Presenta la recuperación de contraseña mediante un enlace por correo.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/layout/adaptive_content.dart';
import '../controllers/ctrl_recover.dart';

// Recibe la acción para regresar al formulario de acceso.
class RecoverScreen extends ConsumerStatefulWidget {
  // Crea la pantalla de recuperación.
  const RecoverScreen({required this.onBackToLogin, super.key});

  final VoidCallback onBackToLogin;

  // Crea el estado local del formulario.
  @override
  ConsumerState<RecoverScreen> createState() => _RecoverScreenState();
}

// Conserva el correo introducido y delega el envío al controlador.
class _RecoverScreenState extends ConsumerState<RecoverScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  // Libera el campo cuando desaparece la pantalla.
  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  // Comprueba el formato básico del correo.
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Escribe un correo electrónico válido.';
    }

    return null;
  }

  // Valida el formulario antes de solicitar el enlace.
  Future<void> _submit() async {
    final state = ref.read(recoverControllerProvider);

    if (state.isLoading || state.asData?.value == true) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    await ref.read(recoverControllerProvider.notifier).send(email: _email.text);
  }

  // Muestra el formulario, la espera o las instrucciones posteriores.
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recoverControllerProvider);
    final loading = state.isLoading;
    final requested = state.asData?.value == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: AdaptiveContent(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  requested ? 'Revisa tu correo' : 'Recupera tu acceso',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                if (requested) ...[
                  Semantics(
                    liveRegion: true,
                    child: const Text(
                      'Si existe una cuenta con ese correo, recibirás '
                      'un enlace para cambiar tu contraseña. '
                      'Revisa también la carpeta de spam.\n\n'
                      'Después de cambiarla, vuelve al acceso e '
                      'ingresa con tu nueva contraseña.',
                    ),
                  ),
                ] else ...[
                  const Text(
                    'Escribe el correo de tu cuenta para solicitar '
                    'un enlace de recuperación.',
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const ValueKey('recover_email'),
                    controller: _email,
                    enabled: !loading,
                    validator: _validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    onFieldSubmitted: (_) {
                      _submit();
                    },
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (state.hasError) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'No pudimos completar la solicitud. '
                        'Revisa tu conexión y el correo. '
                        'Si has realizado varios intentos, espera '
                        'unos minutos antes de reintentarlo.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    onPressed: loading ? null : _submit,
                    child: Text(
                      loading ? 'Solicitando enlace…' : 'Enviar enlace',
                    ),
                  ),
                  if (loading) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(),
                  ],
                ],
                const SizedBox(height: 24),
                TextButton(
                  onPressed: widget.onBackToLogin,
                  child: const Text('Volver al acceso'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
