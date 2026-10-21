// Consulta los servicios publicados y sus fotografías.
import 'package:supabase_flutter/supabase_flutter.dart';

class CatalogPhoto {
  const CatalogPhoto({required this.url, required this.description});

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
    this.startingPriceCents,
    this.minimumMinutes,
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

  // Importe inicial; no representa una cotización final.
  final int? startingPriceCents;

  // Permite mostrar un rango sin reducir el tiempo reservado.
  final int? minimumMinutes;

  String get priceLabel {
    if (isQuote) {
      final starting = startingPriceCents;

      if (starting != null) {
        return 'Desde S/ ${(starting / 100).toStringAsFixed(2)}';
      }

      return 'Por cotizar';
    }

    final price = priceCents;

    if (price == null) {
      return 'Por cotizar';
    }

    return 'S/ ${(price / 100).toStringAsFixed(2)}';
  }

  String _formatDuration(int value) {
    final hours = value ~/ 60;
    final remainder = value % 60;

    if (hours == 0) {
      return '$remainder min';
    }

    return remainder == 0 ? '$hours h' : '$hours h $remainder min';
  }

  String get durationLabel {
    final minimum = minimumMinutes;

    if (minimum != null && minimum > 0 && minimum < minutes) {
      return '${_formatDuration(minimum)} – ${_formatDuration(minutes)}';
    }

    return _formatDuration(minutes);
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
          details,
          categories(name),
          service_images(id, object_path, alt_text, sort_order)
        ''')
        .eq('active', true)
        .order('name')
        .timeout(const Duration(seconds: 30));

    return rows
        .map((row) {
          final category = row['categories'] as Map<String, dynamic>?;

          final details = Map<String, dynamic>.from(
            row['details'] as Map? ?? const {},
          );

          final images = (row['service_images'] as List<dynamic>? ?? const [])
              .map((value) => Map<String, dynamic>.from(value as Map))
              .toList();

          images.sort((a, b) {
            final firstOrder = (a['sort_order'] as num?)?.toInt() ?? 0;
            final secondOrder = (b['sort_order'] as num?)?.toInt() ?? 0;
            final order = firstOrder.compareTo(secondOrder);

            return order != 0
                ? order
                : (a['id'] as String).compareTo(b['id'] as String);
          });

          final photos = images
              .map((image) {
                return CatalogPhoto(
                  url: _client.storage
                      .from('spa-services')
                      .getPublicUrl(image['object_path'] as String),
                  description: image['alt_text'] as String? ?? '',
                );
              })
              .toList(growable: false);

          return CatalogItem(
            id: row['id'] as String,
            name: row['name'] as String,
            category: category?['name'] as String? ?? 'Otros servicios',
            description: row['description'] as String? ?? '',
            minutes: (row['duration_minutes'] as num).toInt(),
            priceCents: (row['price_cents'] as num?)?.toInt(),
            isQuote: row['price_mode'] == 'quote',
            imageUrl: photos.isEmpty ? null : photos.first.url,
            photos: List.unmodifiable(photos),
            startingPriceCents: (details['starting_price_cents'] as num?)
                ?.toInt(),
            minimumMinutes: (details['duration_min_minutes'] as num?)?.toInt(),
          );
        })
        .toList(growable: false);
  }
}
