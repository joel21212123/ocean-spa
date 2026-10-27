// Inicializa Firebase y Supabase antes de mostrar Ocean.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/ocean_app.dart';
import 'core/network/supabase_config.dart';
import 'firebase_options.dart';

// Prepara los servicios y conserva Riverpod como contenedor compartido.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Espera la restauracion de la cuenta al recargar el navegador.
  if (kIsWeb) {
    await FirebaseAuth.instance.authStateChanges().first;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
    // Consulta el token actual en cada solicitud.
    accessToken: () async {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        return null;
      }

      final token = await user.getIdToken();

      // Descarta el token si cambió la cuenta durante la consulta.
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
        throw StateError('La sesión cambió. Inténtalo nuevamente.');
      }

      return token;
    },
  );

  runApp(const ProviderScope(child: OceanApp()));
}
