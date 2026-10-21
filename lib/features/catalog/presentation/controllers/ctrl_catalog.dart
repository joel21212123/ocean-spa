// Coordina la carga del catálogo después de validar la sesión.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../auth/presentation/controllers/ctrl_api_session.dart';
import '../../data/catalog_service.dart';

// Libera el catálogo al abandonar la pantalla.
final catalogProvider = FutureProvider.autoDispose<List<CatalogItem>>((
  ref,
) async {
  await ref.watch(apiSessionProvider.future);

  if (!ref.mounted) {
    return const <CatalogItem>[];
  }

  final service = CatalogService(Supabase.instance.client);
  return service.load();
});
