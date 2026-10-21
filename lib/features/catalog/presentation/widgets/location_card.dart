// Consulta la ubicación publicada; las coordenadas no se fijan en Flutter.
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../auth/presentation/controllers/ctrl_api_session.dart';

class SpaLocation {
  const SpaLocation({required this.name, required this.address, this.point});
  final String name;
  final String address;
  final LatLng? point;

  factory SpaLocation.fromJson(Map<String, dynamic> row) {
    final lat = num.tryParse('${row['latitude']}')?.toDouble();
    final lng = num.tryParse('${row['longitude']}')?.toDouble();
    return SpaLocation(
      name: row['name'] as String,
      address: row['address'] as String,
      point:
          lat != null &&
              lng != null &&
              lat.isFinite &&
              lng.isFinite &&
              lat >= -90 &&
              lat <= 90 &&
              lng >= -180 &&
              lng <= 180
          ? LatLng(lat, lng)
          : null,
    );
  }
}

final spaLocationProvider = FutureProvider.autoDispose
    .family<SpaLocation?, String>((ref, id) async {
      await ref.watch(apiSessionProvider.future);
      final row = await Supabase.instance.client
          .from('locations')
          .select('name,address,latitude,longitude')
          .eq('id', id)
          .eq('active', true)
          .maybeSingle()
          .timeout(const Duration(seconds: 20));
      return row == null ? null : SpaLocation.fromJson(row);
    });

Future<void> _openLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Muestra un resultado recuperable si no hay aplicación disponible.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No pudimos abrir el enlace. Inténtalo otra vez.'),
      ),
    );
  }
}

class LocationCard extends ConsumerWidget {
  const LocationCard({required this.locationId, super.key});
  final String locationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(spaLocationProvider(locationId));
    return location.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(),
      ),
      error: (_, _) => ListTile(
        title: const Text('No pudimos cargar la ubicación'),
        trailing: IconButton(
          tooltip: 'Reintentar ubicación',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(spaLocationProvider(locationId)),
        ),
      ),
      data: (place) {
        if (place == null) return const Text('Ubicación no disponible.');
        return Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: const Color(0xFFF2EAF0),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.location_on_outlined),
                    SizedBox(width: 8),
                    Text(
                      'Dónde te esperamos',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  place.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(place.address),
                const SizedBox(height: 12),
                if (place.point == null)
                  const Text(
                    'El local todavía no ha publicado su punto en el mapa.',
                  )
                else
                  OutlinedButton.icon(
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Ver ubicación'),
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (_) => _LocationSheet(place: place),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LocationSheet extends StatefulWidget {
  const _LocationSheet({required this.place});
  final SpaLocation place;
  @override
  State<_LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<_LocationSheet> {
  final _controller = MapController();
  bool _tileFailed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reportTileError() {
    if (_tileFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tileFailed) setState(() => _tileFailed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final point = place.point!;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    place.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar mapa',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(place.address),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                height: 280,
                child: FlutterMap(
                  mapController: _controller,
                  options: MapOptions(
                    initialCenter: point,
                    initialZoom: 17,
                    minZoom: 3,
                    maxZoom: 19,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'ocean_spa',
                      maxNativeZoom: 19,
                      errorTileCallback: (_, _, _) => _reportTileError(),
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 48,
                          height: 48,
                          alignment: Alignment.topCenter,
                          child: Semantics(
                            label: place.name,
                            child: const Icon(
                              Icons.location_pin,
                              size: 48,
                              color: Color(0xFF76546F),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => _openLink(
                  context,
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
                child: const Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ),
            if (_tileFailed)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'No se cargaron algunas partes del mapa. Puedes abrir la ruta en Google Maps.',
                ),
              ),
            TextButton.icon(
              onPressed: () => _controller.move(point, 17),
              icon: const Icon(Icons.center_focus_strong),
              label: const Text('Centrar en el local'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.directions_outlined),
              label: const Text('Cómo llegar con Google Maps'),
              onPressed: () => _openLink(
                context,
                Uri.https('www.google.com', '/maps/dir/', {
                  'api': '1',
                  'destination': '${point.latitude},${point.longitude}',
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
