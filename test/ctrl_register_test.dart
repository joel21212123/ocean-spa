// Comprueba el registro y sus reintentos sin crear cuentas reales.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ocean_spa/features/auth/data/services/auth_service.dart';
import 'package:ocean_spa/features/auth/presentation/controllers/ctrl_register.dart';

// Sustituye el servicio externo para probar el controlador real.
class MockAuthService extends Mock implements AuthService {}

// Reúne las pruebas de coordinación del registro.
void main() {
  late MockAuthService service;
  late ProviderContainer container;
  late CtrlRegister controller;

  const email = 'cliente@example.com';
  const password = 'ClaveSoloParaPrueba123!';

  // Prepara un controlador aislado y libera sus recursos al finalizar.
  setUp(() {
    service = MockAuthService();
    container = ProviderContainer(
      overrides: [authServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);

    controller = container.read(registerControllerProvider.notifier);

    when(() => service.register(email: email, password: password))
        .thenAnswer((_) async {});

    when(() => service.sendVerificationEmail()).thenAnswer((_) async {});
  });

  // Evita dos registros cuando el usuario pulsa mientras sigue cargando.
  test('Ignora una segunda pulsación durante el registro', () async {
    final pending = Completer<void>();

    when(() => service.register(email: email, password: password))
        .thenAnswer((_) => pending.future);

    final firstRequest = controller.register(email: email, password: password);

    expect(container.read(registerControllerProvider).isLoading, isTrue);

    await controller.register(email: email, password: password);

    pending.complete();
    await firstRequest;

    expect(
      container.read(registerControllerProvider).requireValue,
      VerificationDelivery.sent,
    );

    verify(() => service.register(email: email, password: password)).called(1);
    verify(() => service.sendVerificationEmail()).called(1);
  });

  // Conserva la cuenta creada y reintenta exclusivamente el correo.
  test('Reintenta el correo sin crear otra cuenta', () async {
    when(() => service.sendVerificationEmail()).thenAnswer((_) async {
      throw Exception('Fallo de envío controlado para la prueba.');
    });

    await controller.register(email: email, password: password);

    expect(
      container.read(registerControllerProvider).requireValue,
      VerificationDelivery.failed,
    );

    await controller.register(email: email, password: password);

    when(() => service.sendVerificationEmail()).thenAnswer((_) async {});

    await controller.retryVerification();

    expect(
      container.read(registerControllerProvider).requireValue,
      VerificationDelivery.sent,
    );

    verify(() => service.register(email: email, password: password)).called(1);
    verify(() => service.sendVerificationEmail()).called(2);
  });

  // Impide enviar verificación si Firebase no pudo crear la cuenta.
  test('Expone el fallo de registro y permite intentarlo otra vez', () async {
    when(() => service.register(email: email, password: password))
        .thenAnswer((_) async {
          throw Exception('Fallo de registro controlado para la prueba.');
        });

    await controller.register(email: email, password: password);

    expect(container.read(registerControllerProvider).hasError, isTrue);
    verifyNever(() => service.sendVerificationEmail());

    when(() => service.register(email: email, password: password))
        .thenAnswer((_) async {});

    await controller.register(email: email, password: password);

    expect(
      container.read(registerControllerProvider).requireValue,
      VerificationDelivery.sent,
    );

    verify(() => service.register(email: email, password: password)).called(2);
    verify(() => service.sendVerificationEmail()).called(1);
  });
}
