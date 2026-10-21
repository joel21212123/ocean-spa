// Limita el ancho del contenido y evita obstáculos de la pantalla.
import 'package:flutter/material.dart';

// Centra el contenido en un espacio continuo que no atraviesa bisagras.
class AdaptiveContent extends StatelessWidget {
  // Recibe el contenido que debe adaptarse al espacio disponible.
  const AdaptiveContent({required this.child, super.key});

  final Widget child;

  // Mantiene un ancho legible y respeta zonas seguras y pliegues.
  @override
  Widget build(BuildContext context) {
    return DisplayFeatureSubScreen(
      anchorPoint: Offset.zero,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
