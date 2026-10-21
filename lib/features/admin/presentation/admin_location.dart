import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/admin_catalog.dart';
import '../../catalog/presentation/widgets/location_card.dart';

String _locationError(Object error) {
  if (error is StateError) {
    return error.message;
  }
  if (error is PostgrestException && error.code == '42501') {
    return 'Tu cuenta no tiene permiso para editar el local.';
  }
  return 'No pudimos confirmar la operacion. Actualiza para comprobar los datos guardados.';
}

void _checkLocationAccount(String? uid) {
  if (uid == null || firebase.FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('La cuenta cambio. Vuelve a iniciar sesion.');
  }
}

class AdminLocationButton extends StatelessWidget {
  const AdminLocationButton({super.key});
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.location_on_outlined),
    label: const Text('Datos del local'),
    onPressed: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _LocationsScreen())),
  );
}

class _LocationsScreen extends ConsumerStatefulWidget {
  const _LocationsScreen();
  @override
  ConsumerState<_LocationsScreen> createState() => _LocationsState();
}

class _LocationsState extends ConsumerState<_LocationsScreen> {
  late final String? _uid;
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _checkLocationAccount(_uid);
      final rows = await Supabase.instance.client
          .from('locations')
          .select()
          .order('name')
          .timeout(const Duration(seconds: 25));
      _checkLocationAccount(_uid);
      if (mounted) {
        setState(() => _rows = rows);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = _locationError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(Map<String, dynamic> row) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => _LocationEditor(row: row)));
    if (mounted) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    final same = ref.watch(adminIdentityProvider).asData?.value?.uid == _uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Datos del local'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: !same || role.asData?.value == null
          ? const Center(child: Text('Comprobando permisos...'))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Ubicacion del spa',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Consulta el punto actual o edita los datos que ven los clientes.',
                ),
                const SizedBox(height: 16),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null) Text(_error!),
                for (final row in _rows)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.storefront_outlined),
                      title: Text(row['name'] as String),
                      subtitle: Text(
                        '${row['address']}${row['active'] == true ? '' : ' · Inactivo'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(row),
                    ),
                  ),
                if (!_loading && _error == null && _rows.isEmpty)
                  const Text('No hay locales registrados.'),
              ],
            ),
    );
  }
}

class _LocationEditor extends ConsumerStatefulWidget {
  const _LocationEditor({required this.row});
  final Map<String, dynamic> row;
  @override
  ConsumerState<_LocationEditor> createState() => _LocationEditorState();
}

class _LocationEditorState extends ConsumerState<_LocationEditor> {
  final _form = GlobalKey<FormState>();
  late Map<String, dynamic> _saved;
  late final String? _uid;
  late final TextEditingController _name, _address, _latitude, _longitude;
  bool _editing = false, _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    _saved = Map<String, dynamic>.from(widget.row);
    _name = TextEditingController();
    _address = TextEditingController();
    _latitude = TextEditingController();
    _longitude = TextEditingController();
    _reset();
  }

  void _reset() {
    _name.text = _saved['name'] as String;
    _address.text = _saved['address'] as String;
    _latitude.text = _saved['latitude']?.toString() ?? '';
    _longitude.text = _saved['longitude']?.toString() ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  double? _number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));
  String? _coordinate(String? value, double limit) {
    if (value == null || value.trim().isEmpty) {
      return null;
    }
    final n = _number(value);
    return n == null || !n.isFinite || n.abs() > limit
        ? 'Ingresa un numero entre -$limit y $limit.'
        : null;
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Completa este campo.' : null;
  Future<void> _preview() async {
    final lat = _number(_latitude.text), lng = _number(_longitude.text);
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      setState(
        () => _error = 'Completa ambas coordenadas validas para abrir el mapa.',
      );
      return;
    }
    try {
      final uri = Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '$lat,$lng',
      });
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('No se pudo abrir Google Maps.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'No se pudo abrir Google Maps.');
      }
    }
  }

  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    if (_latitude.text.trim().isEmpty != _longitude.text.trim().isEmpty) {
      setState(
        () => _error = 'Completa ambas coordenadas, o deja ambas vacias para indicar ubicacion pendiente.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _checkLocationAccount(_uid);
      final values = <String, dynamic>{
        'name': _name.text.trim(),
        'address': _address.text.trim(),
        'latitude': _number(_latitude.text),
        'longitude': _number(_longitude.text),
      };
      // Evita sobrescribir una ubicacion modificada desde otro dispositivo.
      var query = Supabase.instance.client
          .from('locations')
          .update(values)
          .eq('id', _saved['id'])
          .eq('name', _saved['name'])
          .eq('address', _saved['address']);
      for (final key in ['latitude', 'longitude']) {
        query = _saved[key] == null
            ? query.isFilter(key, null)
            : query.eq(key, _saved[key]);
      }
      final rows = await query.select().timeout(const Duration(seconds: 25));
      _checkLocationAccount(_uid);
      if (rows.isEmpty) {
        throw StateError(
          'El local cambio o faltan permisos. Sal y vuelve a abrirlo antes de editar.',
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _saved = rows.single;
        _editing = false;
        _reset();
      });
      ref.invalidate(spaLocationProvider(_saved['id'] as String));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Datos del local guardados.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = _locationError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    final same = ref.watch(adminIdentityProvider).asData?.value?.uid == _uid;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Ubicacion del local')),
        body: !same || role.asData?.value == null
            ? const Center(child: Text('Comprobando permisos...'))
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (!_editing) ...[
                    if (_saved['active'] == true)
                      LocationCard(locationId: _saved['id'] as String)
                    else
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '${_saved['name']}\n${_saved['address']}\nLocal inactivo',
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    const Text(
                      'Abrir el mapa no modifica la ubicacion. Los cambios solo se aplican al guardar.',
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => setState(() {
                        _editing = true;
                        _error = null;
                      }),
                      icon: const Icon(Icons.edit_location_alt_outlined),
                      label: const Text('Editar datos'),
                    ),
                  ] else
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _name,
                            enabled: !_busy,
                            maxLength: 150,
                            validator: _required,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del local',
                            ),
                          ),
                          TextFormField(
                            controller: _address,
                            enabled: !_busy,
                            maxLength: 500,
                            minLines: 2,
                            maxLines: 3,
                            validator: _required,
                            decoration: const InputDecoration(
                              labelText: 'Direccion',
                            ),
                          ),
                          TextFormField(
                            controller: _latitude,
                            enabled: !_busy,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            validator: (v) => _coordinate(v, 90),
                            decoration: const InputDecoration(
                              labelText: 'Latitud',
                            ),
                          ),
                          TextFormField(
                            controller: _longitude,
                            enabled: !_busy,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                            validator: (v) => _coordinate(v, 180),
                            decoration: const InputDecoration(
                              labelText: 'Longitud',
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Copia la latitud y longitud del punto correcto de Google Maps. Si dejas ambas vacias, el mapa quedara pendiente.',
                          ),
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _preview,
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('Ver este punto en Google Maps'),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _busy ? null : _save,
                            icon: const Icon(Icons.save_outlined),
                            label: Text(
                              _busy ? 'Guardando...' : 'Guardar cambios',
                            ),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => setState(() {
                                    _reset();
                                    _editing = false;
                                    _error = null;
                                  }),
                            child: const Text('Cancelar cambios'),
                          ),
                        ],
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
