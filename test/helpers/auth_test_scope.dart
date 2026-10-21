// Aísla las pruebas visuales de Firebase y de las cuentas reales.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ocean_spa/features/auth/data/services/auth_service.dart';
import 'package:ocean_spa/features/auth/presentation/controllers/ctrl_register.dart';

// Sustituye únicamente el servicio externo de autenticación.
class MockVisualAuthService extends Mock implements AuthService {}

// Prepara los proveedores con una sesión controlada para cada prueba.
Widget authTestScope(Widget child, {bool hasSession = false}) {
  final service = MockVisualAuthService();
  when(() => service.hasSession).thenReturn(hasSession);
  when(() => service.currentEmail)
      .thenReturn(hasSession ? 'cliente@example.com' : null);

  return ProviderScope(
    overrides: [authServiceProvider.overrideWithValue(service)],
    child: child,
  );
}
