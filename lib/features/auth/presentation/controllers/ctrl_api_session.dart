// Gestiona la preparación del acceso al inicio de Ocean.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../data/services/api_session_service.dart';

// Conserva el resultado mientras la pantalla lo está observando.
final apiSessionProvider = FutureProvider.autoDispose<void>((ref) async {
  final client = http.Client();

  // Cierra las conexiones al abandonar la pantalla o reintentar.
  ref.onDispose(client.close);

  final service = ApiSessionService(FirebaseAuth.instance, client);

  await service.prepare();
});
