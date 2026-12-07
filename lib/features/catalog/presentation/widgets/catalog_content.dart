import '../../../../core/widgets/ocean_horizontal_strip.dart';

// Presenta el catálogo, sus filtros y los favoritos de la cuenta.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/layout/ocean_web_layout.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_service.dart';
import '../controllers/ctrl_catalog.dart';
import '../controllers/ctrl_favorites.dart';
import 'service_availability.dart';
import 'service_gallery.dart';
import 'booking_summary.dart';

const _ink = Color(0xFF362637);
const _muted = Color(0xFF776D78);
const _accent = Color(0xFF76546F);
const _canvas = Color(0xFFFFFCFA);
const _soft = Color(0xFFF2EAF0);

class CatalogContent extends ConsumerStatefulWidget {
  const CatalogContent({this.favoritesOnly = false, super.key});
  final bool favoritesOnly;
  @override
  ConsumerState<CatalogContent> createState() => _CatalogContentState();
}

class _CatalogContentState extends ConsumerState<CatalogContent> {
  String _query = '';
  String? _category;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    setState(() { _query = ''; _category = null; });
  }
  String _normalize(String value) {
    var text = value.toLowerCase().trim();
    const replacements = {
      'á': 'a',
      'é': 'e',
      'í': 'i',
      'ó': 'o',
      'ú': 'u',
      'ü': 'u',
      'ñ': 'n',
    };
    for (final entry in replacements.entries) {
      text = text.replaceAll(entry.key, entry.value);
    }
    return text;
  }

  IconData _icon(String category) {
    final text = _normalize(category);
    if (text.contains('cabello')) {
      return Icons.content_cut_rounded;
    }
    if (text.contains('ceja') || text.contains('pestana')) {
      return Icons.visibility_outlined;
    }
    if (text.contains('manicura') || text.contains('una')) {
      return Icons.back_hand_outlined;
    }
    if (text.contains('pedic')) {
      return Icons.spa_outlined;
    }
    if (text.contains('maquillaje')) {
      return Icons.brush_outlined;
    }
    return Icons.spa_outlined;
  }

  void _openService(CatalogItem item) {
    FocusScope.of(context).unfocus();
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => _ServiceScreen(item: item)));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final favorites = userId == null
        ? const AsyncData<Set<String>>(<String>{})
        : ref.watch(favoritesProvider(userId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        if (kIsWeb)
          Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 16, 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFF3DFE9), Color(0xFFFFF6EF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.favoritesOnly ? 'GUARDADO PARA TI' : 'TU MOMENTO OCEAN',
                        style: const TextStyle(color: _accent, fontSize: 11,
                          letterSpacing: 1.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.favoritesOnly ? 'Tus favoritos' : 'Encuentra tu momento de bienestar',
                        style: const TextStyle(color: _ink, fontFamily: 'serif',
                          fontSize: 30, height: 1.15, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.favoritesOnly
                          ? 'Vuelve a elegir el cuidado que guardaste.'
                          : 'Explora nuestros servicios y elige el horario que mejor se adapte a ti.',
                        style: const TextStyle(color: _muted, height: 1.5),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Actualizar catálogo',
                  onPressed: catalog.isLoading ? null : () {
                    ref.invalidate(catalogProvider);
                    if (userId != null) {
                      ref.invalidate(favoritesProvider(userId));
                    }
                  },
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          )
        else ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.favoritesOnly
                        ? 'GUARDADO PARA TI'
                        : 'TU MOMENTO OCEAN',
                    style: const TextStyle(
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.favoritesOnly
                        ? 'Tus favoritos'
                        : '¿Qué te apetece hoy?',
                    style: const TextStyle(
                      fontSize: 27,
                      height: 1.15,
                      letterSpacing: -.8,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Actualizar catálogo',
              onPressed: catalog.isLoading
                  ? null
                  : () {
                      ref.invalidate(catalogProvider);
                      if (userId != null) {
                        ref.invalidate(favoritesProvider(userId));
                      }
                    },
              icon: const Icon(Icons.refresh_rounded, color: _accent),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          widget.favoritesOnly
              ? 'Ese cuidado que quieres volver a elegir.'
              : 'Descubre un cuidado a tu medida.',
          style: const TextStyle(color: _muted, height: 1.5),
        ),
        ],
        const SizedBox(height: 20),
        TextField(
          controller: _search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Buscar un servicio',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty ? null : IconButton(
              tooltip: 'Limpiar búsqueda',
              onPressed: () { _search.clear(); setState(() => _query = ''); },
              icon: const Icon(Icons.close_rounded),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(color: Color(0xFFE3DCE2)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(color: Color(0xFFE3DCE2)),
            ),
          ),
        ),
        if (favorites.hasError)
          Row(
            children: [
              const Expanded(
                child: Text(
                  'No pudimos consultar tus favoritos.',
                  style: TextStyle(color: _muted),
                ),
              ),
              TextButton(
                onPressed: userId == null
                    ? null
                    : () => ref.invalidate(favoritesProvider(userId)),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        const SizedBox(height: 20),
        catalog.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => Column(
            children: [
              const Text('No pudimos cargar los servicios.'),
              TextButton(
                onPressed: () => ref.invalidate(catalogProvider),
                child: const Text('Reintentar'),
              ),
            ],
          ),
          data: (items) {
            if (items.isEmpty) {
              return const _EmptyMessage(
                icon: Icons.spa_outlined,
                message: 'Todavía no hay servicios publicados.',
              );
            }
            final categories =
                items.map((item) => item.category).toSet().toList()..sort();
            final selected = categories.contains(_category) ? _category : null;
            final saved = favorites.asData?.value ?? <String>{};
            final groups = <String, List<CatalogItem>>{};
            for (final item in items) {
              if (!_normalize('${item.name} ${item.category}')
                  .contains(_normalize(_query))) {
                continue;
              }
              if (selected != null && item.category != selected) {
                continue;
              }
              if (widget.favoritesOnly && !saved.contains(item.id)) {
                continue;
              }
              groups.putIfAbsent(item.category, () => []).add(item);
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, box) {
                    final chips = <Widget>[

                      _categoryChip(
                        'Todo',
                        Icons.apps_rounded,
                        selected == null,
                        () => setState(() => _category = null),
                      ),
                      for (final category in categories)
                        _categoryChip(
                          category,
                          _icon(category),
                          selected == category,
                          () => setState(
                            () => _category = selected == category
                                ? null
                                : category,
                          ),
                        ),

                    ];
                    if (kIsWeb && box.maxWidth >= 600) {
                      return Wrap(spacing: 0, runSpacing: 8, children: chips);
                    }
                    return OceanHorizontalStrip(child: Row(children: chips));
                  },
                ),
                if (kIsWeb)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Row(
                      children: [
                        Expanded(child: Text(
                          '${groups.values.fold<int>(0, (count, list) => count + list.length)} servicios encontrados',
                          style: const TextStyle(color: _muted, fontWeight: FontWeight.w500),
                        )),
                        if (_query.isNotEmpty || selected != null)
                          TextButton(onPressed: _clearFilters, child: const Text('Limpiar filtros')),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                if (widget.favoritesOnly && favorites.isLoading)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (widget.favoritesOnly && favorites.hasError)
                  const _EmptyMessage(
                    icon: Icons.cloud_off_outlined,
                    message: 'Reintenta la consulta de favoritos.',
                  )
                else if (groups.isEmpty)
                  _EmptyMessage(
                    icon: widget.favoritesOnly
                        ? Icons.favorite_border
                        : Icons.search_off,
                    message: widget.favoritesOnly
                        ? 'Guarda los servicios que te gusten tocando el corazón.'
                        : 'No encontramos servicios con esos filtros.',
                  )
                else
                  for (final category in categories.where(
                    groups.containsKey,
                  )) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            category,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.4,
                              color: _ink,
                            ),
                          ),
                        ),
                        Text(
                          '${groups[category]!.length} servicios',
                          style: const TextStyle(fontSize: 12, color: _muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, box) {
                        if (kIsWeb || box.maxWidth >= 600) {
                          final gap = kIsWeb ? OceanWebLayout.catalogGap(box.maxWidth) : 20.0;
                          final columns = kIsWeb ? OceanWebLayout.catalogColumns(box.maxWidth) : ((box.maxWidth + gap) / 260).floor();
                          final cardWidth =
                              (box.maxWidth - gap * (columns - 1)) / columns;

                          return Wrap(
                            spacing: gap,
                            runSpacing: 24,
                            children: [
                              for (final item in groups[category]!)
                                SizedBox(
                                  width: cardWidth,
                                  child: _ServiceCard(
                                    item: item,
                                    onTap: () => _openService(item),
                                  ),
                                ),
                            ],
                          );
                        }

                        final width = (box.maxWidth * .46)
                            .clamp(135.0, 240.0)
                            .toDouble();
                        return OceanHorizontalStrip(
                          key: PageStorageKey(
                            'catalog-${widget.favoritesOnly}-$category',
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final item in groups[category]!)
                                Padding(
                                  padding: const EdgeInsets.only(right: 14),
                                  child: SizedBox(
                                    width: width,
                                    child: _ServiceCard(
                                      item: item,
                                      onTap: () => _openService(item),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 28),
                  ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _categoryChip(
    String text,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      showCheckmark: false,
      avatar: Icon(icon, size: 18, color: selected ? Colors.white : _accent),
      label: Text(text),
      selected: selected,
      selectedColor: _ink,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        color: selected ? Colors.white : _ink,
        fontWeight: FontWeight.w500,
      ),
      side: BorderSide(color: selected ? _ink : const Color(0xFFE3DCE2)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      onSelected: (_) => onTap(),
    ),
  );
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.item, required this.onTap});
  final CatalogItem item;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: kIsWeb ? Colors.white : Colors.transparent,
    shape: kIsWeb ? RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xFFE9DEE6)),
    ) : null,
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: kIsWeb ? const EdgeInsets.all(10) : EdgeInsets.zero,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: _ServiceImage(item: item),
              ),
              Positioned(
                top: 6,
                right: 6,
                child: _FavoriteButton(serviceId: item.id),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w600,
              color: _ink,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            item.durationLabel,
            style: const TextStyle(fontSize: 12, color: _muted),
          ),
          const SizedBox(height: 6),
          Text(
            item.priceLabel,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          if (kIsWeb) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            const Row(children: [
              Expanded(child: Text('Ver servicio', style: TextStyle(color: _accent, fontWeight: FontWeight.w600, fontSize: 12))),
              Icon(Icons.arrow_forward_rounded, color: _accent, size: 16),
            ]),
          ],
        ],
        ),
      ),
    ),
  );
}

class _FavoriteButton extends ConsumerWidget {
  const _FavoriteButton({required this.serviceId});

  final String serviceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return const SizedBox.shrink();
    }

    final favorites = ref.watch(favoritesProvider(userId));
    final busy = ref.watch(
      favoriteChangesProvider.select((ids) => ids.contains(serviceId)),
    );
    final saved = favorites.asData?.value.contains(serviceId) ?? false;
    final waiting = busy || favorites.isLoading;
    final failed = favorites.hasError;

    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1,
      child: IconButton(
        tooltip: failed
            ? 'Reintentar favoritos'
            : saved
            ? 'Quitar de favoritos'
            : 'Guardar en favoritos',
        onPressed: waiting
            ? null
            : () async {
                if (failed) {
                  ref.invalidate(favoritesProvider(userId));
                  return;
                }

                try {
                  await ref
                      .read(favoriteChangesProvider.notifier)
                      .setFavorite(
                        userId: userId,
                        serviceId: serviceId,
                        saved: !saved,
                      );
                } catch (_) {
                  if (!context.mounted) {
                    return;
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'No pudimos actualizar el favorito. '
                        'Revisa tu conexión e inténtalo nuevamente.',
                      ),
                    ),
                  );
                }
              },
        icon: waiting
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(
                failed
                    ? Icons.refresh_rounded
                    : saved
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _accent,
                size: 22,
              ),
      ),
    );
  }
}

class _ServiceScreen extends ConsumerWidget {
  const _ServiceScreen({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gallery = ServiceGallery(key: ValueKey('gallery-${item.id}'), item: item);
    final details = <Widget>[
          Text(
            item.category.toUpperCase(),
            style: const TextStyle(
              color: _accent,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            item.name,
            style: const TextStyle(
              color: _ink,
              fontSize: 30,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              Chip(
                avatar: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(item.durationLabel),
                backgroundColor: Colors.white,
              ),
              Chip(label: Text(item.priceLabel), backgroundColor: _soft),
            ],
          ),
          if (item.description.trim().isNotEmpty) ...[
            const SizedBox(height: 24),
            const Text(
              'Acerca del servicio',
              style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              item.description,
              style: const TextStyle(color: _muted, fontSize: 16, height: 1.65),
            ),
          ],
    ];
    final availability = ServiceAvailability(
            key: ValueKey(item.id),
            serviceId: item.id,
            onReview: (slot) {
              final uid = FirebaseAuth.instance.currentUser?.uid;
              if (uid == null) {
                return;
              }
              final date = slot.startsAt.toUtc().subtract(
                const Duration(hours: 5),
              );
              final key =
                  '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
              ref.invalidate(
                serviceAvailabilityProvider((
                  serviceId: item.id,
                  date: key,
                  userId: uid,
                )),
              );
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BookingSummaryScreen(item: item, slot: slot),
                ),
              );
            },
          );
    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: _canvas,
        title: Text(item.category),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _FavoriteButton(serviceId: item.id),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, box) {
          final desktop = kIsWeb && OceanWebLayout.isDesktop(box.maxWidth);
          if (!desktop) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                gallery,
                const SizedBox(height: 26),
                ...details,
                availability,
                const SizedBox(height: 24),
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 40),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1160),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: gallery),
                      const SizedBox(width: 32),
                      Expanded(
                        flex: 5,
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ...details,
                                const Divider(height: 40),
                                availability,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// Usa exclusivamente la imagen publicada para el servicio.
class _ServiceImage extends StatelessWidget {
  const _ServiceImage({required this.item});

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: _soft,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.spa_outlined, color: _accent, size: 38),
            const SizedBox(height: 10),
            Text(
              item.imageUrl == null
                  ? 'Sin fotografía publicada'
                  : 'Imagen no disponible',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );

    return AspectRatio(
      aspectRatio: 1.05,
      child: item.imageUrl == null
          ? fallback
          : Image.network(
              item.imageUrl!,
              fit: BoxFit.cover,
              semanticLabel: item.name,
              cacheWidth: 640,
              frameBuilder: (context, child, frame, synchronous) {
                if (synchronous || frame != null) {
                  return child;
                }

                return const ColoredBox(
                  color: _soft,
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

class _EmptyMessage extends StatelessWidget {
  const _EmptyMessage({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Icon(icon, size: 38, color: _accent),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
