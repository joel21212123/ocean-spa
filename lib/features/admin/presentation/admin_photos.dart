import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/admin_catalog.dart';
import '../../catalog/presentation/controllers/ctrl_catalog.dart';

final _db = Supabase.instance.client;
final _bucket = _db.storage.from('spa-services');
void _checkAccount(String? uid) {
  if (uid == null || firebase.FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('La cuenta cambio. Vuelve a iniciar sesion.');
  }
}

String _photoError(Object e) {
  if (e is PostgrestException) {
    if (e.code == 'PGRST202') {
      return 'La API no encuentra la funcion de fotos. Comprueba la instalacion y actualiza su cache.';
    }
    if (e.code == '42501') {
      return 'Esta cuenta no tiene permiso para administrar fotos.';
    }
    if (e.code == '22023') {
      return e.message;
    }
  }
  if (e is StorageException) {
    return 'Storage: ${e.message}';
  }
  if (e is StateError) {
    return e.message;
  }
  return 'No pudimos confirmar la operacion. Actualiza o reintenta; las subidas pendientes conservan su ruta.';
}

Future<void> _attach(String service, String path, String alt) async {
  await _db
      .rpc(
        'ocean_photo_attach',
        params: {'p_service': service, 'p_path': path, 'p_alt': alt},
      )
      .timeout(const Duration(seconds: 30));
}

bool _existsError(StorageException e) =>
    e.statusCode == '409' || e.message.toLowerCase().contains('already exists');

// Rutas verificadas en el CSV del usuario. Los originales se conservan.
List<String> _initialSources(String name, String category) {
  final n = name.toLowerCase();
  final c = category.toLowerCase();
  if (c.contains('manicura') || c == 'uñas') {
    return [
      if (n.contains('acr')) 'Unas acrilicas, mano con francesa.png',
      'Manicura nude sobre lino marfil1.png',
    ];
  }
  if (c.contains('pedic')) {
    return [
      'Pedicura pie con esmalte rosado.png',
      'Pedicura relajante sobre toalla de marfil2.png',
    ];
  }
  if (c.contains('cejas')) {
    return [
      'Cejas, primer plano del rostro.png',
      'Mirada natural y ceja suave5.png',
    ];
  }
  if (c.contains('maquillaje')) {
    return ['Retrato de maquillaje suave y luminoso4.png'];
  }
  if (c.contains('depil')) {
    return ['Depilacin profesional con cera de miel6.png'];
  }
  if (c.contains('cabello') || c.contains('cuidado')) {
    if (n.contains('alisad') || n.contains('planchado')) {
      return ['Alisado, cabello lacio.png'];
    }
    if (n.contains('hidrat') || n.contains('botox')) {
      return ['Hidratacion cabello en lavacabezas.png'];
    }
    if (n.contains('balayage')) {
      return [
        'Balayage, cabello con ondas y mechas.png',
        'Ondas castaas con balayage caramelo3.png',
      ];
    }
    return ['Ondas castaas con balayage caramelo3.png'];
  }
  return [];
}

class AdminInitialPhotosButton extends StatelessWidget {
  const AdminInitialPhotosButton({super.key});
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.collections_outlined),
    label: const Text('Aplicar fotos iniciales'),
    onPressed: () => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const _InitialPhotosScreen()),
    ),
  );
}

class _InitialPhotosScreen extends ConsumerStatefulWidget {
  const _InitialPhotosScreen();
  @override
  ConsumerState<_InitialPhotosScreen> createState() =>
      _InitialPhotosScreenState();
}

class _InitialPhotosScreenState extends ConsumerState<_InitialPhotosScreen> {
  bool _busy = false;
  String? _message;
  Future<void> _run() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Aplicar fotos iniciales'),
        content: const Text(
          'Usaremos las imagenes referenciales que ya subiste desde la PC. Se copiaran a cada servicio compatible. Los servicios con fotos propias se conservaran. Manten esta pantalla abierta hasta terminar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    final uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    setState(() {
      _busy = true;
      _message = 'Preparando catalogo...';
    });
    var done = 0;
    try {
      final catalog = await ref.read(adminCatalogProvider.future);
      for (final service in catalog.services) {
        _checkAccount(uid);
        final id = service['id'] as String;
        final category = catalog.categories.where(
          (c) => c['id'] == service['category_id'],
        );
        final sources = _initialSources(
          service['name'] as String,
          category.isEmpty ? '' : category.first['name'] as String,
        );
        if (sources.isEmpty) {
          continue;
        }
        final photos = await _db
            .from('service_images')
            .select('object_path')
            .eq('service_id', id)
            .timeout(const Duration(seconds: 30));
        if (photos.any(
          (p) =>
              !(p['object_path'] as String).startsWith('services/$id/inicial_'),
        )) {
          continue;
        }
        if (mounted) {
          setState(() => _message = 'Aplicando: ${service['name']}');
        }
        for (var i = 0; i < sources.length; i++) {
          _checkAccount(uid);
          final path = 'services/$id/inicial_${i + 1}.png';
          if (photos.any((p) => p['object_path'] == path)) {
            continue;
          }
          try {
            await _bucket
                .copy('services/${sources[i]}', path)
                .timeout(const Duration(seconds: 60));
          } on StorageException catch (e) {
            if (!_existsError(e)) {
              rethrow;
            }
          }
          _checkAccount(uid);
          await _attach(id, path, 'Imagen referencial generada con IA.');
        }
        done++;
      }
      if (mounted) {
        setState(
          () => _message = 'Carga terminada. $done servicios revisados.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _message =
              '${_photoError(e)} Puedes repetir la carga para continuar.',
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(catalogProvider);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Fotos iniciales')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _run,
              icon: const Icon(Icons.collections_outlined),
              label: Text(
                _busy ? 'Aplicando fotos...' : 'Aplicar fotos iniciales',
              ),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message!),
              ),
          ],
        ),
      ),
    ),
  );
}

class _PendingPhoto {
  _PendingPhoto(this.file, this.path, this.mime);
  final XFile file;
  final String path;
  final String mime;
  bool uploaded = false;
}

class AdminPhotosScreen extends ConsumerStatefulWidget {
  const AdminPhotosScreen({
    required this.serviceId,
    required this.serviceName,
    super.key,
  });
  final String serviceId, serviceName;
  @override
  ConsumerState<AdminPhotosScreen> createState() => _AdminPhotosScreenState();
}

class _AdminPhotosScreenState extends ConsumerState<AdminPhotosScreen> {
  late final String? _uid;
  final List<_PendingPhoto> _pending = [];
  List<Map<String, dynamic>> _photos = [];
  bool _busy = false, _loading = true, _reference = false;
  String? _error;
  String _progress = '';
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    unawaited(_load());
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _recover());
    }
  }

  Future<void> _load() async {
    try {
      _checkAccount(_uid);
      final rows = await _db
          .from('service_images')
          .select()
          .eq('service_id', widget.serviceId)
          .order('sort_order')
          .order('id')
          .timeout(const Duration(seconds: 30));
      _checkAccount(_uid);
      if (mounted) {
        setState(() {
          _photos = rows;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _photoError(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _recover() async {
    try {
      final result = await ImagePicker().retrieveLostData();
      if (!mounted || result.isEmpty) {
        return;
      }
      final files = result.files;
      if (files == null || files.isEmpty) {
        setState(
          () => _error = 'No se pudo recuperar la seleccion. Selecciona las fotos nuevamente.',
        );
        return;
      }
      final use = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Fotos recuperadas'),
          content: Text(
            'Android interrumpio una seleccion. ¿Quieres agregar estas ${files.length} fotos a ${widget.serviceName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Descartar'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Agregar'),
            ),
          ],
        ),
      );
      if (mounted && use == true) {
        await _queue(files);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Selecciona las fotos otra vez si Android interrumpio la seleccion.',
        );
      }
    }
  }

  String? _format(Uint8List b) {
    if (b.length >= 3 && b[0] == 255 && b[1] == 216 && b[2] == 255) {
      return 'jpeg';
    }
    if (b.length >= 8 &&
        b[0] == 137 &&
        b[1] == 80 &&
        b[2] == 78 &&
        b[3] == 71) {
      return 'png';
    }
    if (b.length >= 12 &&
        String.fromCharCodes(b.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(b.sublist(8, 12)) == 'WEBP') {
      return 'webp';
    }
    return null;
  }

  Future<void> _queue(List<XFile> files) async {
    final prepared = <_PendingPhoto>[];
    for (final file in files) {
      if (await file.length() > 5 * 1024 * 1024) {
        throw StateError('Cada foto debe pesar como maximo 5 MB.');
      }
      final format = _format(await file.readAsBytes());
      if (format == null) {
        throw StateError('Selecciona fotos JPG, PNG o WEBP.');
      }
      final random = Random.secure();
      final token = List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join();
      prepared.add(
        _PendingPhoto(
          file,
          'services/${widget.serviceId}/foto_$token.${format == 'jpeg' ? 'jpg' : format}',
          'image/$format',
        ),
      );
    }
    _pending.addAll(prepared);
    await _upload();
  }

  Future<void> _chooseStored() async {
    if (_busy || _pending.isNotEmpty) {
      return;
    }
    final selected = await Navigator.of(context).push<List<_StoredPhoto>>(
      MaterialPageRoute(builder: (_) => const _StoredPhotosScreen()),
    );
    if (!mounted || selected == null || selected.isEmpty) {
      return;
    }
    await _mutate(() async {
      for (final photo in selected) {
        _checkAccount(_uid);
        final ownPrefix = 'services/${widget.serviceId}/';
        final extension = photo.path.split('.').last.toLowerCase();
        final path = photo.path.startsWith(ownPrefix)
            ? photo.path
            : '${ownPrefix}guardada_${photo.id.replaceAll('-', '')}.$extension';
        if (path != photo.path) {
          try {
            await _bucket
                .copy(photo.path, path)
                .timeout(const Duration(seconds: 60));
          } on StorageException catch (e) {
            if (!_existsError(e)) {
              rethrow;
            }
          }
        }
        _checkAccount(_uid);
        await _attach(
          widget.serviceId,
          path,
          _reference ? 'Imagen referencial.' : '',
        );
      }
    });
  }

  Future<void> _pick() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _progress = 'Seleccionando fotos...';
    });
    try {
      final files = await ImagePicker().pickMultiImage(
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (!mounted) {
        return;
      }
      _checkAccount(_uid);
      await _queue(files);
    } catch (e) {
      if (mounted) {
        setState(() => _error = _photoError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _upload() async {
    if (mounted) {
      setState(() {
        _busy = true;
        _error = null;
      });
    }
    try {
      while (_pending.isNotEmpty) {
        final p = _pending.first;
        _checkAccount(_uid);
        if (mounted) {
          setState(
            () => _progress = 'Subiendo fotos: ${_pending.length} pendientes',
          );
        }
        if (!p.uploaded) {
          try {
            await _bucket
                .uploadBinary(
                  p.path,
                  await p.file.readAsBytes(),
                  fileOptions: FileOptions(contentType: p.mime, upsert: false),
                )
                .timeout(const Duration(seconds: 90));
          } on StorageException catch (e) {
            if (!_existsError(e)) {
              rethrow;
            }
          }
          p.uploaded = true;
        }
        _checkAccount(_uid);
        await _attach(
          widget.serviceId,
          p.path,
          _reference ? 'Imagen referencial.' : '',
        );
        _pending.removeAt(0);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = _photoError(e));
      }
    } finally {
      await _load();
      if (mounted) {
        ref.invalidate(catalogProvider);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _order(int from, int to) async {
    final ids = _photos.map((p) => p['id'] as String).toList();
    ids.insert(to, ids.removeAt(from));
    await _mutate(() async {
      await _db
          .rpc(
            'ocean_photo_order',
            params: {'p_service': widget.serviceId, 'p_ids': ids},
          )
          .timeout(const Duration(seconds: 30));
    });
  }

  Future<void> _mutate(Future<void> Function() action) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _progress = 'Guardando...';
    });
    try {
      _checkAccount(_uid);
      await action();
    } catch (e) {
      if (mounted) {
        setState(() => _error = _photoError(e));
      }
    } finally {
      await _load();
      if (mounted) {
        ref.invalidate(catalogProvider);
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _remove(Map<String, dynamic> photo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar foto'),
        content: const Text(
          'Esta foto se quitara del servicio. Las fotos de otros servicios no cambian.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) {
      return;
    }
    await _mutate(() async {
      final deleted = await _db
          .from('service_images')
          .delete()
          .eq('id', photo['id'])
          .eq('service_id', widget.serviceId)
          .select('id')
          .timeout(const Duration(seconds: 30));
      if (deleted.isEmpty) {
        throw StateError(
          'La foto ya no existe o faltan permisos. Actualiza la galeria.',
        );
      }
      _checkAccount(_uid);
      try {
        await _bucket
            .remove([photo['object_path'] as String])
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw StateError(
          'Foto retirada del catalogo. No se pudo borrar su archivo de Storage; puede limpiarse desde Supabase.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    final uid = ref.watch(adminIdentityProvider).asData?.value?.uid;
    final allowed = uid == _uid && role.asData?.value != null;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Fotos del servicio'),
          actions: [
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _error = null);
                      unawaited(_load());
                    },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: !allowed
            ? const Center(
                child: Text('Comprobando permisos de administrador...'),
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    widget.serviceName,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'La primera foto es la portada. Usa las flechas para ordenar el carrusel.',
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Imagenes referenciales'),
                    value: _reference,
                    onChanged: _busy || _pending.isNotEmpty
                        ? null
                        : (v) => setState(() => _reference = v),
                  ),
                  FilledButton.icon(
                    onPressed: _busy || _pending.isNotEmpty ? null : _pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Agregar varias fotos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy || _pending.isNotEmpty
                        ? null
                        : _chooseStored,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Elegir fotos guardadas'),
                  ),
                  if (_pending.isNotEmpty)
                    OutlinedButton(
                      onPressed: _busy ? null : _upload,
                      child: Text('Reintentar ${_pending.length} pendientes'),
                    ),
                  if (_busy)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          const LinearProgressIndicator(),
                          const SizedBox(height: 8),
                          Text(_progress),
                        ],
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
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
                  if (_loading)
                    const Center(child: CircularProgressIndicator()),
                  if (!_loading && _photos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Este servicio todavia no tiene fotos.'),
                    ),
                  for (var i = 0; i < _photos.length; i++)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 4 / 3,
                            child: Image.network(
                              _bucket.getPublicUrl(
                                _photos[i]['object_path'] as String,
                              ),
                              fit: BoxFit.cover,
                              cacheWidth: 900,
                              errorBuilder: (_, e, s) => const Center(
                                child: Text('No se pudo cargar la foto.'),
                              ),
                            ),
                          ),
                          if ((_photos[i]['alt_text'] as String).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(_photos[i]['alt_text'] as String),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Text(
                                    i == 0 ? 'Portada' : 'Foto ${i + 1}',
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Usar como portada',
                                onPressed: _busy || i == 0
                                    ? null
                                    : () => _order(i, 0),
                                icon: Icon(
                                  i == 0 ? Icons.star : Icons.star_border,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Anterior',
                                onPressed: _busy || i == 0
                                    ? null
                                    : () => _order(i, i - 1),
                                icon: const Icon(Icons.arrow_upward),
                              ),
                              IconButton(
                                tooltip: 'Siguiente',
                                onPressed: _busy || i == _photos.length - 1
                                    ? null
                                    : () => _order(i, i + 1),
                                icon: const Icon(Icons.arrow_downward),
                              ),
                              IconButton(
                                tooltip: 'Eliminar',
                                onPressed: _busy
                                    ? null
                                    : () => _remove(_photos[i]),
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _StoredPhoto {
  const _StoredPhoto(this.id, this.path, this.name);
  final String id, path, name;
}

// Explora los archivos existentes; la asignacion conserva el original.
class _StoredPhotosScreen extends ConsumerStatefulWidget {
  const _StoredPhotosScreen();
  @override
  ConsumerState<_StoredPhotosScreen> createState() =>
      _StoredPhotosScreenState();
}

class _StoredPhotosScreenState extends ConsumerState<_StoredPhotosScreen> {
  final _selected = <String, _StoredPhoto>{};
  final _items = <FileObject>[];
  late final String? _uid;
  String _folder = 'services';
  String? _error;
  bool _loading = false, _more = true;
  int _offset = 0;

  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    unawaited(_load(reset: true));
  }

  Future<void> _load({bool reset = false, String? folder}) async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _folder = folder ?? _folder;
        _offset = 0;
        _items.clear();
        _more = true;
      }
    });
    try {
      _checkAccount(_uid);
      final rows = await _bucket
          .list(
            path: _folder,
            searchOptions: SearchOptions(
              limit: 60,
              offset: _offset,
              sortBy: const SortBy(column: 'name', order: 'asc'),
            ),
          )
          .timeout(const Duration(seconds: 30));
      _checkAccount(_uid);
      if (!mounted) {
        return;
      }
      setState(() {
        _offset += rows.length;
        _more = rows.length == 60;
        for (final row in rows) {
          if (!_items.any((e) => e.name == row.name)) {
            _items.add(row);
          }
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = _photoError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  bool _isImage(FileObject file) =>
      file.id != null &&
      RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(file.name);

  String _path(FileObject file) => '$_folder/${file.name}';

  void _toggle(FileObject file) {
    final path = _path(file);
    setState(() {
      if (_selected.containsKey(path)) {
        _selected.remove(path);
      } else {
        _selected[path] = _StoredPhoto(file.id!, path, file.name);
      }
    });
  }

  void _preview(FileObject file) {
    final url = _bucket.getPublicUrl(_path(file));
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Text(file.name),
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, e, s) => const Text(
                  'No se pudo cargar la foto.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    final uid = ref.watch(adminIdentityProvider).asData?.value?.uid;
    final allowed = uid == _uid && role.asData?.value != null;
    final folders = _items.where((e) => e.id == null).toList();
    final photos = _items.where(_isImage).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fotos guardadas'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _loading ? null : () => _load(reset: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      bottomNavigationBar: !allowed
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _selected.isEmpty || _loading
                      ? null
                      : () =>
                            Navigator.of(context)
                                .pop(_selected.values.toList()),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text('Agregar ${_selected.length} al servicio'),
                ),
              ),
            ),
      body: !allowed
          ? const Center(child: Text('Comprobando permisos...'))
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Selecciona las fotos que quieres agregar. Toca la lupa para ampliarlas.',
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _folder == 'services'
                              ? 'Galeria general'
                              : 'Carpeta: $_folder',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        if (_folder != 'services')
                          TextButton.icon(
                            onPressed: _loading
                                ? null
                                : () {
                                    final parts = _folder.split('/')
                                      ..removeLast();
                                    unawaited(
                                      _load(
                                        reset: true,
                                        folder: parts.join('/'),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.folder_open),
                            label: const Text('Carpeta anterior'),
                          ),
                        if (_error != null) ...[
                          Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                          TextButton(
                            onPressed: _loading ? null : () => _load(),
                            child: const Text('Reintentar'),
                          ),
                        ],
                        for (final folder in folders)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.folder_outlined),
                            title: Text(
                              folder.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: _loading
                                ? null
                                : () =>
                                      _load(reset: true, folder: _path(folder)),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisExtent: 215,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final photo = photos[index];
                      final selected = _selected.containsKey(_path(photo));
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        color: selected ? const Color(0xFFEADDEA) : null,
                        child: InkWell(
                          onTap: () => _toggle(photo),
                          child: Column(
                            children: [
                              Expanded(
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.network(
                                      _bucket.getPublicUrl(_path(photo)),
                                      fit: BoxFit.cover,
                                      cacheWidth: 400,
                                      errorBuilder: (_, e, s) => const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                        ),
                                      ),
                                      loadingBuilder:
                                          (context, child, progress) =>
                                              progress == null
                                              ? child
                                              : const Center(
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                ),
                                    ),
                                    Positioned(
                                      left: 4,
                                      top: 4,
                                      child: CircleAvatar(
                                        radius: 15,
                                        backgroundColor: selected
                                            ? const Color(0xFF795A78)
                                            : Colors.white,
                                        child: Icon(
                                          selected ? Icons.check : Icons.add,
                                          size: 20,
                                          color: selected
                                              ? Colors.white
                                              : const Color(0xFF795A78),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      right: 4,
                                      bottom: 4,
                                      child: IconButton.filledTonal(
                                        tooltip: 'Ampliar',
                                        onPressed: () => _preview(photo),
                                        icon: const Icon(Icons.zoom_in),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  photo.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }, childCount: photos.length),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        if (_loading) const CircularProgressIndicator(),
                        if (!_loading && _more)
                          OutlinedButton(
                            onPressed: () => _load(),
                            child: const Text('Ver mas'),
                          ),
                        if (!_loading &&
                            !_more &&
                            photos.isEmpty &&
                            folders.isEmpty &&
                            _error == null)
                          const Text('No hay fotos en esta carpeta.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
