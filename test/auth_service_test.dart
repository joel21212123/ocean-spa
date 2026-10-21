// Comprueba las protecciones del registro y la verificación sin usar internet.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ocean_spa/features/auth/data/services/auth_service.dart';

// Sustituye las operaciones externas de Firebase durante las pruebas.
class MockFirebaseAuth extends Mock implements FirebaseAuth {}

// Representa una sesión controlada exclusivamente para las pruebas.
class MockUser extends Mock implements User {}

// Reúne las pruebas del servicio real de autenticación.
void main() {
  late MockFirebaseAuth firebase;
  late MockUser user;
  late AuthService service;

  // Prepara una sesión sin verificar para cada caso independiente.
  setUp(() {
    firebase = MockFirebaseAuth();
    user = MockUser();
    service = AuthService(firebase);

    when(() => firebase.currentUser).thenReturn(user);
    when(() => firebase.setLanguageCode('es')).thenAnswer((_) async {});
    when(() => user.uid).thenReturn('usuario-prueba');
    when(() => user.emailVerified).thenReturn(false);
    when(() => user.reload()).thenAnswer((_) async {});
  });

  // Impide sustituir una sesión existente mediante otro registro.
  test('Rechaza crear otra cuenta cuando existe una sesión', () async {
    await expectLater(
      service.register(
        email: 'cliente@example.com',
        password: 'ClaveSoloParaPrueba123!',
      ),
      throwsA(isA<StateError>()),
    );

    verifyNever(
      () => firebase.createUserWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  // Evita intentar verificar un correo sin una cuenta autenticada.
  test('Rechaza enviar verificación sin sesión', () async {
    when(() => firebase.currentUser).thenReturn(null);

    await expectLater(
      service.sendVerificationEmail(),
      throwsA(isA<StateError>()),
    );

    verifyNever(() => user.sendEmailVerification());
  });

  // Permite reintentar el correo sin repetir el registro de la cuenta.
  test('Permite reintentar después de un fallo de envío', () async {
    when(() => user.sendEmailVerification()).thenAnswer((_) async {
      throw FirebaseAuthException(code: 'network-request-failed');
    });

    await expectLater(
      service.sendVerificationEmail(),
      throwsA(isA<FirebaseAuthException>()),
    );

    when(() => user.sendEmailVerification()).thenAnswer((_) async {});
    await service.sendVerificationEmail();

    verify(() => user.sendEmailVerification()).called(2);
    verifyNever(
      () => firebase.createUserWithEmailAndPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    );
  });

  // Evita dar por verificado un correo que Firebase todavía no confirmó.
  test('Devuelve falso cuando el correo sigue sin verificar', () async {
    expect(await service.refreshEmailVerification(), isFalse);

    verify(() => user.reload()).called(1);
    verifyNever(() => user.getIdToken(true));
  });

  // Exige renovar el token para reflejar la verificación confirmada.
  test('Renueva el token después de verificar el correo', () async {
    when(() => user.reload()).thenAnswer((_) async {
      when(() => user.emailVerified).thenReturn(true);
    });
    when(() => user.getIdToken(true)).thenAnswer((_) async => 'token-prueba');

    expect(await service.refreshEmailVerification(), isTrue);

    verify(() => user.reload()).called(1);
    verify(() => user.getIdToken(true)).called(1);
  });
}
