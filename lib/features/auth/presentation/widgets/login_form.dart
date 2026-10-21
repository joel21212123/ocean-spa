// Presenta el formulario y delega la autenticación al controlador.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/ctrl_login.dart';

// Conserva los campos y la visibilidad de la contraseña.
class LoginForm extends ConsumerStatefulWidget {
  // Crea el formulario de acceso.
  const LoginForm({super.key});

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

// Gestiona únicamente el estado local del formulario.
class _LoginFormState extends ConsumerState<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscurePassword = true;

  // Libera los campos cuando desaparece el formulario.
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // Comprueba el formato básico antes de enviar el correo.
  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Escribe un correo electrónico válido.';
    }
    return null;
  }

  // Exige una contraseña sin modificar su contenido.
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Escribe tu contraseña.';
    }
    return null;
  }

  // Alterna la visibilidad sin cambiar la contraseña.
  void _togglePassword() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  // Valida y envía una sola solicitud al controlador.
  Future<void> _submit() async {
    if (ref.read(loginControllerProvider).isLoading) {
      return;
    }
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    await ref
        .read(loginControllerProvider.notifier)
        .signIn(email: _email.text, password: _password.text);
  }

  // Refleja la carga y los errores sin mostrar detalles internos.
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginControllerProvider);
    final loading = state.isLoading;

    return Form(
      key: _formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('login_email'),
              controller: _email,
              enabled: !loading,
              validator: _validateEmail,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('login_password'),
              controller: _password,
              enabled: !loading,
              validator: _validatePassword,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              enableSuggestions: false,
              autocorrect: false,
              onFieldSubmitted: (_) {
                _submit();
              },
              decoration: InputDecoration(
                labelText: 'Contraseña',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Mostrar contraseña'
                      : 'Ocultar contraseña',
                  onPressed: loading ? null : _togglePassword,
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (state.hasError) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  'No pudimos completar el acceso. Revisa tu correo, '
                  'contraseña y conexión e inténtalo nuevamente.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: loading ? null : _submit,
              child: Text(loading ? 'Ingresando…' : 'Ingresar'),
            ),
            if (loading) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }
}
