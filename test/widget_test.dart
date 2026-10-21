// Verifica los campos y destinos actuales del acceso de Ocean.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/app/ocean_app.dart';
import 'package:ocean_spa/app/router/app_router.dart';
import 'package:ocean_spa/features/auth/presentation/screens/login_screen.dart';

import 'helpers/auth_test_scope.dart';

// Reúne las pruebas visuales sin conectarse a Firebase.
void main() {
  // Comprueba los campos mientras el ingreso sigue pendiente de integración.
  // Comprueba los campos y que el botón permite enviar el formulario.
  testWidgets('Login muestra campos y permite enviar el formulario', (
    tester,
  ) async {
    await tester.pumpWidget(authTestScope(const OceanApp()));
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();

    expect(find.text('Correo electrónico'), findsOneWidget);
    expect(find.text('Contraseña'), findsOneWidget);

    final botonIngresar = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Ingresar'),
    );

    expect(botonIngresar.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  for (final link in {
    'Crear cuenta': 'Crear cuenta',
    '¿Olvidaste tu contraseña?': 'Recuperar contraseña',
  }.entries) {
    // Comprueba cada destino y conserva el regreso al acceso.
    testWidgets('Abre ${link.value} y vuelve al login', (tester) async {
      await tester.pumpWidget(authTestScope(const OceanApp()));
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(OceanApp)),
      );
      final router = container.read(appRouterProvider);

      await tester.ensureVisible(find.text(link.key));
      await tester.tap(find.text(link.key));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, link.value), findsOneWidget);

      if (link.key == 'Crear cuenta') {
        expect(find.byKey(const ValueKey('register_email')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('register_confirmation')),
          findsOneWidget,
        );
        expect(find.text('Esta sección aún no está habilitada.'), findsNothing);
      }

      router.pop();
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('login_email')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // Comprueba que mostrar la contraseña conserva el texto escrito.
  testWidgets('Mostrar contraseña conserva su contenido', (tester) async {
    await tester.pumpWidget(
      authTestScope(
        MaterialApp(
          home: LoginScreen(onSignUp: () {}, onRecover: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('login_password'));
    await tester.ensureVisible(field);
    await tester.enterText(field, 'SoloParaPrueba123');
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pumpAndSettle();

    final editable = tester.widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );

    expect(editable.obscureText, isFalse);
    expect(editable.controller.text, 'SoloParaPrueba123');
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 840.0]) {
    // Comprueba el acceso con texto ampliado en distintos anchos.
    testWidgets('Login adaptable a ancho $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        authTestScope(
          MaterialApp(
            // Amplía el texto para detectar problemas de distribución.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: LoginScreen(onSignUp: () {}, onRecover: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Crear cuenta'));

      expect(find.text('Crear cuenta'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
