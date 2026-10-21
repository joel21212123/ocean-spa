// Comprueba el acceso sin utilizar cuentas reales ni conectarse a Firebase.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:ocean_spa/features/auth/data/services/auth_service.dart';

// Sustituye la dependencia externa de autenticación.
class MockSignInAuth extends Mock implements FirebaseAuth {}

// Representa la respuesta del proveedor en estas pruebas.
class MockSignInCredential extends Mock implements UserCredential {}

// Reúne las condiciones que debe respetar el inicio de sesión.
void main() {
  late MockSignInAuth firebase;
  late AuthService service;

  // Prepara un servicio independiente y sin sesión para cada prueba.
  setUp(() {
    firebase = MockSignInAuth();
    service = AuthService(firebase);
    when(() => firebase.currentUser).thenReturn(null);
  });

  // Quita espacios del correo, pero conserva exactamente la contraseña.
  test('Envía el correo limpio y conserva la contraseña', () async {
    when(
      () => firebase.signInWithEmailAndPassword(
        email: 'cliente@example.com',
        password: ' Clave123! ',
      ),
    ).thenAnswer((_) async => MockSignInCredential());

    await expectLater(
      service.signIn(email: '  cliente@example.com  ', password: ' Clave123! '),
      completes,
    );

    verify(
      () => firebase.signInWithEmailAndPassword(
        email: 'cliente@example.com',
        password: ' Clave123! ',
      ),
    ).called(1);
  });

  // Impide que un rechazo del proveedor se convierta en un acceso exitoso.
  test('Comunica el rechazo de credenciales', () async {
    final failure = FirebaseAuthException(code: 'invalid-credential');

    when(
      () => firebase.signInWithEmailAndPassword(
        email: 'cliente@example.com',
        password: 'Incorrecta123!',
      ),
    ).thenAnswer((_) async => throw failure);

    await expectLater(
      service.signIn(email: 'cliente@example.com', password: 'Incorrecta123!'),
      throwsA(same(failure)),
    );
  });
}
