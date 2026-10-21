// Contiene únicamente la animación de aparición de la bienvenida.
import 'package:flutter/material.dart';

// Muestra el contenido con una aparición breve o sin movimiento.
class WelcomeAnimation extends StatelessWidget {
  // Recibe la interfaz que se mostrará progresivamente.
  const WelcomeAnimation({required this.child, super.key});

  final Widget child;

  // Respeta la preferencia de reducir movimiento del sistema.
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      child: child,
      // Aplica la aparición sin ejecutar acciones de negocio.
      builder: (context, opacity, content) {
        return Opacity(opacity: opacity, child: content);
      },
    );
  }
}
