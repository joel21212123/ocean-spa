// Consulta y modifica los favoritos de la cuenta autenticada.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../auth/presentation/controllers/ctrl_api_session.dart';

// Mantiene separados los favoritos de cada usuario.
final favoritesProvider = FutureProvider.autoDispose
    .family<Set<String>, String>((ref, userId) async {
      await ref.watch(apiSessionProvider.future);

      if (!ref.mounted) {
        return <String>{};
      }

      if (FirebaseAuth.instance.currentUser?.uid != userId) {
        throw StateError('La sesión cambió.');
      }

      final rows = await Supabase.instance.client
          .from('service_favorites')
          .select('service_id')
          .eq('user_id', userId)
          .timeout(const Duration(seconds: 30));

      if (FirebaseAuth.instance.currentUser?.uid != userId) {
        throw StateError('La sesión cambió.');
      }

      return rows.map((row) => row['service_id'] as String).toSet();
    });

// Evita solicitudes simultáneas sobre los favoritos de esta cuenta.
final favoriteChangesProvider =
    NotifierProvider.autoDispose<FavoriteChanges, Set<String>>(
      FavoriteChanges.new,
    );

class FavoriteChanges extends Notifier<Set<String>> {
  @override
  Set<String> build() => <String>{};

  Future<void> setFavorite({
    required String userId,
    required String serviceId,
    required bool saved,
  }) async {
    if (state.contains(serviceId)) {
      return;
    }

    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('Necesitas iniciar sesión nuevamente.');
    }

    state = {...state, serviceId};

    try {
      final table = Supabase.instance.client.from('service_favorites');

      if (saved) {
        try {
          await table
              .insert({'user_id': userId, 'service_id': serviceId})
              .timeout(const Duration(seconds: 30));
        } on PostgrestException catch (error) {
          // Ya guardado desde otra pantalla o dispositivo.
          if (error.code != '23505') {
            rethrow;
          }
        }
      } else {
        await table
            .delete()
            .eq('user_id', userId)
            .eq('service_id', serviceId)
            .timeout(const Duration(seconds: 30));
      }
    } finally {
      if (ref.mounted) {
        ref.invalidate(favoritesProvider(userId));
        state = {...state}..remove(serviceId);
      }
    }
  }
}
