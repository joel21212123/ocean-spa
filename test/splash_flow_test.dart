// Comprueba la secuencia visual antes de entrar al formulario de Ocean.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/auth_test_scope.dart';

import 'package:ocean_spa/app/ocean_app.dart';
import 'package:ocean_spa/features/auth/presentation/screens/splash_screen.dart';

// Reúne las pruebas de presentación y reducción de movimiento.
void main() {
  // Comprueba que el formulario aparece después de la presentación.
  testWidgets('Presentación antes del login', (tester) async {
    await tester.pumpWidget(authTestScope(const OceanApp()));
    expect(find.text('Ingresar'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Correo electrónico'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Comprueba que el nombre aparece después de comenzar el símbolo.
  testWidgets('El nombre no aparece de golpe al iniciar', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SplashScreen(onFinished: () {})));
    await tester.pump(const Duration(milliseconds: 500));
    final hidden = tester.widget<Opacity>(
      find.byKey(const ValueKey('splash_name_visibility')),
    );
    expect(hidden.opacity, 0);
    await tester.pump(const Duration(milliseconds: 4000));
    final visible = tester.widget<Opacity>(
      find.byKey(const ValueKey('splash_name_visibility')),
    );
    expect(visible.opacity, 1);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  // Comprueba que reducir movimiento termina sin esperar la presentación.
  testWidgets('Reducir movimiento evita la espera del splash', (tester) async {
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          // Registra la finalización sin simular acciones de autenticación.
          child: SplashScreen(
            onFinished: () {
              completed++;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(completed, 1);
    await tester.pump(const Duration(seconds: 4));
    expect(completed, 1);
    expect(tester.takeException(), isNull);
  });
}
