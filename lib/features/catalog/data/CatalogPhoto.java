// Consulta los servicios publicados y sus fotografías.
import 'package:supabase_flutter/supabase_flutter.dart';

class CatalogPhoto {
  const CatalogPhoto({
    required this.url,
    required this.description,
  });

  final String url;
  final String description;
}

class CatalogItem {
  const CatalogItem({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.minutes,
    required this.priceCents,
    required this.isQuote,
    required this.imageUrl,
    this.photos = const [],
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final int minutes;
  final int? priceCents;
  final bool isQuote;
  final String? imageUrl;
  final List<CatalogPhoto> photos;

  String get priceLabel {
    if (isQuote || priceCents == null) {
      return 'Por cotizar';
    }

    return 'S/ ${(priceCents! / 100).toStringAsFixed(2)}';
  }

  String get durationLabel {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;

    if (hours == 0) {
      return '$remainder min';
    }

    return remainder == 0 ? '$hours h' : '$hours h $remainder min';
  }
}

class CatalogService {
  const CatalogService(this._client);

  final SupabaseClient _client;

  Future<List<CatalogItem>> load() async {
    final rows = await _client
        .from('services')
        .select('''
          id,
          name,
          description,
          duration_minutes,
          price_mode,
          price_cents,
          categories(name),
          service_images(id, object_path, alt_text, sort_order)
        ''')
        .eq('active', true)
        .order('name')
        .timeout(const Duration(seconds: 30));

    return rows.map((row) {
      final category = row['categories'] as Map<String, dynamic>?;

      final images = (row['service_images'] as List<dynamic>)
          .map((value) => Map<String, dynamic>.from(value as Map))
          .toList();

      images.sort((a, b) {
        final order = (a['sort_order'] as int).compareTo(
          b['sort_order'] as int,
        );

        return order != 0
            ? order
            : (a['id'] as String).compareTo(b['id'] as String);
      });

      final photos = images.map((image) {
        return CatalogPhoto(
          url: _client.storage
              .from('spa-services')
              .getPublicUrl(image['object_path'] as String),
          description: image['alt_text'] as String? ?? '',
        );
      }).toList(growable: false);

      return CatalogItem(
        id: row['id'] as String,
        name: row['name'] as String,
        category: category?['name'] as String? ?? 'Otros servicios',
        description: row['description'] as String,
        minutes: row['duration_minutes'] as int,
        priceCents: row['price_cents'] as int?,
        isQuote: row['price_mode'] == 'quote',
        imageUrl: photos.isEmpty ? null : photos.first.url,
        photos: List.unmodifiable(photos),
      );
    }).toList(growable: false);
  }
}