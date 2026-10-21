// Presenta la identidad del spa y las opciones de acceso.
import 'package:flutter/material.dart';

import '../../../../core/layout/adaptive_content.dart';
import '../animations/welcome_animation.dart';

// Compone la bienvenida y comunica las acciones al router.
class WelcomeScreen extends StatelessWidget {
  // Recibe las acciones de ingreso y creación de cuenta.
  const WelcomeScreen({
    required this.onSignIn,
    required this.onSignUp,
    super.key,
  });

  final VoidCallback onSignIn;
  final VoidCallback onSignUp;

  // Construye una bienvenida desplazable para pantallas pequeñas.
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: AdaptiveContent(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: WelcomeAnimation(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/images/ocean_logo.jpeg',
                    fit: BoxFit.contain,
                    semanticLabel: 'Logo de Ocean Beauty & Spa',
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'Un momento para ti',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Belleza y bienestar en Ocean Beauty & Spa.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: onSignIn,
                  child: const Text('Ingresar'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: onSignUp,
                  child: const Text('Crear cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
