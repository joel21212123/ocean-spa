// Identifica las rutas de acceso mientras se construyen los formularios.
import 'package:flutter/material.dart';

import '../../../../core/layout/adaptive_content.dart';

// Señala una sección aún no habilitada sin simular autenticación.
class AccessStageScreen extends StatelessWidget {
  // Recibe el nombre de la sección en preparación.
  const AccessStageScreen({required this.title, super.key});

  final String title;

  // Presenta el estado temporal de la sección y permite volver atrás.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const AdaptiveContent(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text(
            'Esta sección aún no está habilitada.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
