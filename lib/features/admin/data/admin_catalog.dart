import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';

// Observa la cuenta Firebase actual.
final adminIdentityProvider = StreamProvider.autoDispose<firebase.User?>(
  (ref) => firebase.FirebaseAuth.instance.authStateChanges(),
);

// Comprueba los permisos administrativos en la base de datos.
final adminRoleProvider = FutureProvider.autoDispose<String?>((ref) async {
  final timer = Timer(const Duration(seconds: 30), ref.invalidateSelf);
  ref.onDispose(timer.cancel);

  final identity = ref.watch(adminIdentityProvider);

  if (identity.isLoading) {
    return null;
  }

  if (identity.hasError) {
    throw StateError('No se pudo leer la sesión.');
  }

  final user = identity.asData?.value;

  if (user == null) {
    return null;
  }

  await ref.watch(apiSessionProvider.future);

  final row = await Supabase.instance.client
      .from('staff_accounts')
      .select('role,active')
      .eq('user_id', user.uid)
      .maybeSingle()
      .timeout(const Duration(seconds: 20));

  if (firebase.FirebaseAuth.instance.currentUser?.uid != user.uid) {
    throw StateError('La sesión cambió.');
  }

  if (row == null || row['active'] != true) {
    return null;
  }

  final role = row['role'] as String?;

  return role == 'owner' || role == 'manager' ? role : null;
});

// Agrupa los datos necesarios para administrar servicios.
class AdminCatalog {
  const AdminCatalog(this.services, this.categories, this.specialists);

  final List<Map<String, dynamic>> services;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> specialists;
}

// Consulta el catálogo después de comprobar los permisos.
final adminCatalogProvider = FutureProvider.autoDispose<AdminCatalog>((
  ref,
) async {
  final role = await ref.watch(adminRoleProvider.future);

  if (role == null) {
    throw StateError('Acceso restringido.');
  }

  final uid = firebase.FirebaseAuth.instance.currentUser?.uid;
  final db = Supabase.instance.client;

  final results = await Future.wait([
    db
        .from('services')
        .select('*,specialist_services(specialist_id)')
        .order('name'),
    db.from('categories').select('id,name').order('name'),
    db
        .from('specialists')
        .select('id,display_name,active')
        .order('display_name'),
  ]).timeout(const Duration(seconds: 25));

  if (firebase.FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('La sesión cambió.');
  }

  return AdminCatalog(results[0], results[1], results[2]);
});

// Traduce los errores a mensajes para el administrador.
String adminErrorMessage(Object error) {
  if (error is TimeoutException) {
    return 'La respuesta tardó demasiado. '
        'Actualiza la lista antes de volver a guardar.';
  }

  if (error is PostgrestException) {
    if (error.code == '23505') {
      return 'Ya existe un servicio con ese nombre.';
    }

    if (error.code == '42501') {
      return 'Tu cuenta no tiene permiso para realizar esta acción.';
    }

    if (error.code == '22023') {
      return error.message;
    }

    if (error.code == 'PGRST202') {
      return 'Falta instalar la función SQL del panel. '
          'Ejecuta 01_admin_servicios.sql.';
    }

    if (error.code == '23514') {
      return 'Los datos no cumplen las reglas del servicio. '
          'Revisa duración y precio.';
    }
  }

  return 'No pudimos completar la operación. '
      'Revisa la conexión y actualiza la lista.';
}
