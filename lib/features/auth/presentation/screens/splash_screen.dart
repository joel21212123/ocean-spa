// Define los textos y la identidad visual de la presentación.
import 'package:flutter/material.dart';

import '../../../../app/theme/ocean_theme.dart';
import '../animations/splash_animation.dart';

// Muestra la presentación de Ocean antes del formulario de acceso.
class SplashScreen extends StatelessWidget {
  // Recibe la acción de navegación que se ejecutará al terminar.
  const SplashScreen({required this.onFinished, super.key});

  final VoidCallback onFinished;

  // Mantiene los textos separados del dibujo y de los tiempos de animación.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OceanTheme.plum,
      body: SplashAnimation(
        onFinished: onFinished,
        name: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'OCEAN',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 40,
                letterSpacing: 4,
                color: OceanTheme.pink,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'BEAUTY & SPA',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 16,
                letterSpacing: 2,
                color: OceanTheme.pink,
              ),
            ),
          ],
        ),
        message: const Text(
          'Tu momento de bienestar',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w500,
            color: OceanTheme.pink,
          ),
        ),
        description: const Text(
          'Belleza y cuidado, pensados para ti.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: OceanTheme.pink),
        ),
      ),
    );
  }
}
