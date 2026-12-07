// Centraliza las operaciones de registro y verificación con Firebase.
import 'package:firebase_auth/firebase_auth.dart';

// Permite gestionar la cuenta sin depender de componentes visuales.
class AuthService {
  // Recibe Firebase para permitir pruebas con una dependencia controlada.
  const AuthService(this._auth);

  final FirebaseAuth _auth;

  // Obtiene el correo de la sesión actual.
  String? get currentEmail => _auth.currentUser?.email;

  // Indica si el correo de la sesión actual está verificado.
  bool get isEmailVerified => _auth.currentUser?.emailVerified ?? false;

  // Indica si existe una sesión, aunque su correo aún no esté verificado.
  bool get hasSession => _auth.currentUser != null;

  // Crea una cuenta y conserva la sesión para verificar su correo.
  Future<void> register({
    required String email,
    required String password,
  }) async {
    if (hasSession) {
      throw StateError('Cierra la sesión actual antes de crear otra cuenta.');
    }

    await _auth.setLanguageCode('es');

    await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // El nombre de presentación es independiente del correo de acceso.
  Future<void> setDisplayName(String name) async {
    final user = _requireUser();
    final value = name.trim();
    if (value.isEmpty || value.runes.length > 100) return;
    await user.updateDisplayName(value);
  }

  // Define el acceso que implementaremos después de comprobar sus pruebas.
  // Inicia sesión con Firebase sin modificar la contraseña introducida.
  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Solicita el correo de verificación sin volver a crear la cuenta.
  Future<void> sendVerificationEmail() async {
    final user = _requireUser();

    if (user.emailVerified) {
      return;
    }

    await _auth.setLanguageCode('es');
    await user.sendEmailVerification();
  }

  // Consulta la verificación actual y renueva el token cuando se confirma.
  Future<bool> refreshEmailVerification() async {
    final previousUser = _requireUser();
    await previousUser.reload();

    final currentUser = _requireUser();

    if (currentUser.uid != previousUser.uid) {
      throw StateError('La sesión cambió. Vuelve a iniciar sesión.');
    }

    if (!currentUser.emailVerified) {
      return false;
    }

    await currentUser.getIdToken(true);
    return true;
  }

  // Solicita un enlace de recuperación sin revelar si el correo está registrado.
  Future<void> sendPasswordReset({required String email}) async {
    await _auth.setLanguageCode('es');

    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      if (error.code == 'user-not-found') {
        return;
      }
      rethrow;
    }
  }

  // Cierra la sesión para permitir el acceso con otra cuenta.
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // Exige una sesión para realizar operaciones sobre el usuario actual.
  User _requireUser() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Necesitas iniciar sesión para continuar.');
    }

    return user;
  }
}
