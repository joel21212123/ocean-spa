// Prepara el acceso de la cuenta autenticada mediante la API de Ocean.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../../../../core/network/api_config.dart';

// Conserva un mensaje seguro para mostrar en la pantalla.
class ApiSessionException implements Exception {
  const ApiSessionException(this.message);

  final String message;

  @override
  String toString() => message;
}

// Separa la comunicación HTTP de los controladores y las pantallas.
class ApiSessionService {
  const ApiSessionService(this._auth, this._client);

  final FirebaseAuth _auth;
  final http.Client _client;

  // Verifica la cuenta en el servidor y actualiza sus permisos.
  Future<void> prepare() async {
    final watch = Stopwatch()..start();
    void checkpoint(String stage) {
      if (kDebugMode) {
        debugPrint('[Ocean acceso] $stage: ${watch.elapsedMilliseconds} ms');
      }
    }

    try {
      final user = _auth.currentUser;

      if (user == null) {
        throw const ApiSessionException(
          'Tu sesión terminó. Vuelve a iniciar sesión.',
        );
      }

      final uid = user.uid;
      final token = await user.getIdToken().timeout(
        const Duration(seconds: 20),
      );
      checkpoint('Token Firebase recibido');

      _checkCurrentUser(uid);

      if (token == null || token.isEmpty) {
        throw const ApiSessionException(
          'No pudimos recuperar tu sesión. Vuelve a iniciar sesión.',
        );
      }

      final request = http.Request('POST', ApiConfig.sessionUri)
        // Evita reenviar credenciales a una dirección redirigida.
        ..followRedirects = false
        ..headers.addAll({
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        });

      // El límite incluye recibir las cabeceras y el cuerpo.
      final response = await _client
          .send(request)
          .then((stream) => http.Response.fromStream(stream))
          .timeout(ApiConfig.timeout);
      checkpoint('Respuesta API recibida');

      _checkCurrentUser(uid);

      if (response.statusCode == 401) {
        throw const ApiSessionException(
          'Tu sesión ya no es válida. Cierra sesión e ingresa nuevamente.',
        );
      }

      if (response.statusCode == 403) {
        throw const ApiSessionException(
          'No se pudo autorizar esta cuenta. Comprueba que tu correo '
          'esté verificado y vuelve a iniciar sesión.',
        );
      }

      if (response.statusCode != 200) {
        throw const ApiSessionException(
          'No pudimos preparar tu acceso. Inténtalo nuevamente.',
        );
      }

      final Object? data = jsonDecode(utf8.decode(response.bodyBytes));

      if (data is! Map<String, dynamic> ||
          data['userId'] != uid ||
          data['emailVerified'] != true ||
          data['refreshRequired'] is! bool) {
        throw const ApiSessionException(
          'No pudimos validar la respuesta del servidor.',
        );
      }

      // Obtiene los permisos nuevos cuando el servidor los acaba de asignar.
      final result = await user
          .getIdTokenResult(data['refreshRequired'] == true)
          .timeout(const Duration(seconds: 20));
      checkpoint('Permisos comprobados');

      _checkCurrentUser(uid);

      if (result.claims?['role'] != 'authenticated' ||
          result.claims?['email_verified'] != true) {
        throw const ApiSessionException(
          'Los permisos de tu cuenta todavía no están disponibles. '
          'Pulsa Reintentar.',
        );
      }
    } on TimeoutException {
      throw const ApiSessionException(
        'El servidor está tardando en responder. Inténtalo nuevamente.',
      );
    } on http.ClientException {
      throw const ApiSessionException(
        'No pudimos conectar con Ocean. Revisa tu conexión a internet.',
      );
    } on FormatException {
      throw const ApiSessionException(
        'El servidor devolvió una respuesta que no pudimos interpretar.',
      );
    } on FirebaseAuthException catch (error) {
      if (error.code == 'network-request-failed') {
        throw const ApiSessionException(
          'No pudimos consultar tu sesión. Revisa tu conexión a internet.',
        );
      }

      throw const ApiSessionException(
        'No pudimos validar tu cuenta. Cierra sesión e ingresa nuevamente.',
      );
    } finally {
      checkpoint('Fin de preparación');
      watch.stop();
    }
  }

  // Impide utilizar un resultado si la cuenta cambió durante la solicitud.
  void _checkCurrentUser(String uid) {
    if (_auth.currentUser?.uid != uid) {
      throw const ApiSessionException(
        'La sesión cambió. Vuelve a iniciar sesión.',
      );
    }
  }
}
