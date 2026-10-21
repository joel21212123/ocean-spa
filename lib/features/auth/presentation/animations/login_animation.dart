// Define la animación de entrada del contenido del login.
import 'package:flutter/material.dart';

// Muestra el contenido con una aparición y un desplazamiento suaves.
class LoginAnimation extends StatelessWidget {
  // Recibe el contenido que aparecerá al entrar al login.
  const LoginAnimation({required this.child, super.key});

  final Widget child;

  // Respeta las preferencias de accesibilidad al mostrar el contenido.
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      child: child,
      // Aplica la aparición sin reconstruir el formulario en cada cuadro.
      builder: (context, value, content) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 18 * (1 - value)),
            child: content,
          ),
        );
      },
    );
  }
}
