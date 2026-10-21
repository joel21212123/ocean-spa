// Configura la apariencia y navegación de Ocean.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/ocean_theme.dart';

// Reúne el tema y las rutas sin contener lógica de autenticación.
class OceanApp extends ConsumerWidget {
  // Crea la raíz visual de la aplicación.
  const OceanApp({super.key});

  // Construye la aplicación con el router compartido.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Ocean Beauty & Spa',
      debugShowCheckedModeBanner: false,
      theme: OceanTheme.lightTheme,
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
