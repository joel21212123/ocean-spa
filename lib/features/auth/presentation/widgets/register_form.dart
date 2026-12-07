// Presenta y valida los datos necesarios para registrar una cuenta.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/ctrl_register.dart';

// Comunica a la pantalla cuándo existe una cuenta pendiente de verificar.
class RegisterForm extends ConsumerStatefulWidget {
  // Recibe la acción que abrirá la pantalla de verificación.
  const RegisterForm({required this.onRegistered, super.key});

  final VoidCallback onRegistered;

  // Crea los recursos locales del formulario.
  @override
  ConsumerState<RegisterForm> createState() => _RegisterFormState();
}

// Conserva los campos y las preferencias visuales del registro.
class _RegisterFormState extends ConsumerState<RegisterForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  bool _hidePassword = true;

  // Libera los campos cuando se cierra el formulario.
  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  // Comprueba un formato básico antes de enviar el correo a Firebase.
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Escribe tu correo electrónico.';
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Revisa el formato del correo.';
    }

    return null;
  }

  // Exige al menos ocho caracteres sin modificar la contraseña escrita.
  String? _validatePassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Usa al menos 8 caracteres.';
    }

    return null;
  }

  // Evita registrar una contraseña distinta de su confirmación.
  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Repite tu contraseña.';
    }

    if (value != _password.text) {
      return 'Las contraseñas no coinciden.';
    }

    return null;
  }

  // Alterna la visibilidad de ambos campos de contraseña.
  void _togglePassword() {
    setState(() {
      _hidePassword = !_hidePassword;
    });
  }

  // Valida los campos y delega el registro al controlador.
  Future<void> _submit() async {
    if (ref.read(registerControllerProvider).isLoading) {
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    FocusScope.of(context).unfocus();

    await ref
        .read(registerControllerProvider.notifier)
        .register(email: _email.text, password: _password.text, displayName: _name.text);

    if (!mounted) {
      return;
    }

    final delivery = ref.read(registerControllerProvider).asData?.value;

    if (delivery != null) {
      _password.clear();
      _confirmation.clear();
      widget.onRegistered();
    }
  }

  // Distribuye campos, errores y el botón de envío según el estado.
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(registerControllerProvider);
    final loading = state.isLoading;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const ValueKey('register_name'),
            controller: _name,
            enabled: !loading,
            maxLength: 100,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Nombre o alias (opcional)', helperText: 'Puedes editarlo en tu perfil después.'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('register_email'),
            controller: _email,
            enabled: !loading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            validator: _validateEmail,
            decoration: const InputDecoration(
              labelText: 'Correo electrónico',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('register_password'),
            controller: _password,
            enabled: !loading,
            obscureText: _hidePassword,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            validator: _validatePassword,
            decoration: InputDecoration(
              labelText: 'Contraseña',
              helperText: 'Mínimo 8 caracteres.',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: loading ? null : _togglePassword,
                tooltip: _hidePassword
                    ? 'Mostrar contraseñas'
                    : 'Ocultar contraseñas',
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const ValueKey('register_confirmation'),
            controller: _confirmation,
            enabled: !loading,
            obscureText: _hidePassword,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            validator: _validateConfirmation,
            // Permite enviar desde el teclado con las mismas validaciones.
            onFieldSubmitted: (_) {
              _submit();
            },
            decoration: const InputDecoration(
              labelText: 'Repetir contraseña',
              border: OutlineInputBorder(),
            ),
          ),
          if (state.hasError) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: Text(
                'No pudimos crear la cuenta. Revisa tu conexión y los datos. '
                'Si ya tienes una cuenta, inicia sesión.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: loading ? null : _submit,
            child: Text(loading ? 'Creando cuenta…' : 'Crear cuenta'),
          ),
          if (loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(semanticsLabel: 'Registro en curso'),
          ],
        ],
      ),
    );
  }
}
