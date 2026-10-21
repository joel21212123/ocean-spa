import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';

class CustomerProfile {
  const CustomerProfile(this.name, this.phone);
  final String name;
  final String? phone;
}

class ProfileException implements Exception {
  const ProfileException(this.message);
  final String message;
}

class CustomerProfiles {
  static void checkIdentity(String uid) {
    if (FirebaseAuth.instance.currentUser?.uid != uid) {
      throw const ProfileException('La cuenta cambió. Vuelve al inicio.');
    }
  }

  static Future<CustomerProfile?> load(String uid) async {
    checkIdentity(uid);
    final row = await Supabase.instance.client
        .from('profiles')
        .select('display_name, phone')
        .eq('user_id', uid)
        .maybeSingle()
        .timeout(const Duration(seconds: 20));
    checkIdentity(uid);
    return row == null
        ? null
        : CustomerProfile(
            row['display_name'] as String,
            row['phone'] as String?,
          );
  }

  static Future<void> save(String uid, String name, String phone) async {
    checkIdentity(uid);
    final values = <String, dynamic>{
      'display_name': name.trim(),
      'phone': phone.trim().isEmpty ? null : phone.trim(),
    };
    final existing = await load(uid);
    checkIdentity(uid);
    if (existing == null) {
      try {
        await Supabase.instance.client
            .from('profiles')
            .insert({'user_id': uid, ...values})
            .timeout(const Duration(seconds: 20));
      } on PostgrestException catch (error) {
        // Another device may have created the same account's profile meanwhile.
        if (error.code != '23505') {
          rethrow;
        }
        checkIdentity(uid);
        await _update(uid, values);
      }
    } else {
      await _update(uid, values);
    }
    checkIdentity(uid);
    final saved = await load(uid);
    if (saved == null ||
        saved.name != values['display_name'] ||
        saved.phone != values['phone']) {
      throw const ProfileException(
        'No pudimos verificar los datos guardados. Revisa tu perfil e inténtalo otra vez.',
      );
    }
  }

  static Future<void> _update(String uid, Map<String, dynamic> values) async {
    checkIdentity(uid);
    // Only editable columns: never change the account identifier or roles.
    await Supabase.instance.client
        .from('profiles')
        .update(values)
        .eq('user_id', uid)
        .select('user_id')
        .single()
        .timeout(const Duration(seconds: 20));
  }
}

final customerProfileProvider = FutureProvider.autoDispose
    .family<CustomerProfile?, String>((ref, uid) async {
      await ref.watch(apiSessionProvider.future);
      return CustomerProfiles.load(uid);
    });

String profileError(Object error) {
  if (error is ProfileException) {
    return error.message;
  }
  if (error is TimeoutException) {
    return 'La conexión está tardando. Reintenta; tus datos escritos siguen aquí.';
  }
  if (error is PostgrestException && error.code == '42501') {
    return 'No pudimos acceder a tu perfil. Vuelve a iniciar sesión. Si continúa, revisaremos los permisos de tu cuenta.';
  }
  return 'No pudimos guardar o consultar tu perfil. Revisa tu conexión e inténtalo nuevamente.';
}
