import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/admin_catalog.dart';
import 'admin_location.dart';
import '../../appointments/presentation/appointments_screen.dart';
import 'admin_agenda.dart';
import 'admin_photos.dart';
import 'admin_income_screen.dart';
import '../promotions/admin_campaign_screen.dart';
import '../operators/operator_panel.dart';
import '../operators/agenda_dashboard.dart';
import '../operators/agenda_dashboard_model.dart';
import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../../catalog/presentation/controllers/ctrl_catalog.dart';

class AdminEntry extends ConsumerWidget {
  const AdminEntry({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(adminRoleProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (error, stack) => TextButton.icon(
            onPressed: () => ref.invalidate(adminRoleProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar consulta de permisos'),
          ),
          data: (role) => role == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.tune),
                    label: const Text('Panel del spa'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const _AdminDashboard(),
                      ),
                    ),
                  ),
                ),
        );
  }
}

class AdminServicesScreen extends ConsumerStatefulWidget {
  const AdminServicesScreen({super.key});
  @override
  ConsumerState<AdminServicesScreen> createState() =>
      _AdminServicesScreenState();
}

class _AdminServicesScreenState extends ConsumerState<AdminServicesScreen> {
  String _query = '';
  bool _hiddenOnly = false;
  Future<void> _edit(AdminCatalog catalog, Map<String, dynamic>? row) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _ServiceEditor(catalog: catalog, row: row),
      ),
    );
    if (!mounted || saved != true) {
      return;
    }
    ref.invalidate(adminCatalogProvider);
    ref.invalidate(catalogProvider);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Servicio guardado.')));
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Administrar servicios'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () {
              ref.invalidate(adminRoleProvider);
              ref.invalidate(adminCatalogProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: role.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, s) => Center(child: Text(adminErrorMessage(e))),
        data: (value) => value == null
            ? const Center(child: Text('Esta cuenta no tiene acceso al panel.'))
            : ref
                  .watch(adminCatalogProvider)
                  .when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, s) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(adminErrorMessage(e)),
                      ),
                    ),
                    data: (catalog) {
                      final rows = catalog.services
                          .where(
                            (row) =>
                                (!_hiddenOnly || row['active'] != true) &&
                                (row['name'] as String).toLowerCase().contains(
                                  _query.toLowerCase(),
                                ),
                          )
                          .toList();
                      return Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 800),
                          child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              const AdminInitialPhotosButton(),
                              const AppointmentsButton(admin: true),
                              const AdminAgendaButton(),
                              const AdminLocationButton(),
                              Text(
                                'Tu catálogo',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Actualiza lo que tus clientes pueden elegir. Ocultar un servicio conserva sus datos y reservas anteriores.',
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: () => _edit(catalog, null),
                                icon: const Icon(Icons.add),
                                label: const Text('Crear servicio'),
                              ),
                              const SizedBox(height: 16),
                              TextField(
                                decoration: const InputDecoration(
                                  labelText: 'Buscar servicio',
                                  prefixIcon: Icon(Icons.search),
                                ),
                                onChanged: (v) => setState(() => _query = v),
                              ),
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: FilterChip(
                                  label: const Text('Solo ocultos'),
                                  selected: _hiddenOnly,
                                  onSelected: (v) =>
                                      setState(() => _hiddenOnly = v),
                                ),
                              ),
                              Text('${rows.length} servicios'),
                              const SizedBox(height: 12),
                              if (rows.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'No hay servicios para este filtro.',
                                  ),
                                ),
                              for (final row in rows)
                                Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    title: Text(row['name'] as String),
                                    subtitle: Text(
                                      '${row['duration_minutes']} min · ${row['active'] == true ? 'Publicado' : 'Oculto'}',
                                    ),
                                    leading: Icon(
                                      row['active'] == true
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          tooltip: 'Fotos del servicio',
                                          icon: const Icon(
                                            Icons.photo_library_outlined,
                                          ),
                                          onPressed: () => Navigator.of(context)
                                              .push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      AdminPhotosScreen(
                                                        serviceId:
                                                            row['id'] as String,
                                                        serviceName:
                                                            row['name']
                                                                as String,
                                                      ),
                                                ),
                                              ),
                                        ),
                                        const Icon(Icons.chevron_right),
                                      ],
                                    ),
                                    onTap: () => _edit(catalog, row),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

class _ServiceEditor extends ConsumerStatefulWidget {
  const _ServiceEditor({required this.catalog, this.row});
  final AdminCatalog catalog;
  final Map<String, dynamic>? row;
  @override
  ConsumerState<_ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends ConsumerState<_ServiceEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name,
      _description,
      _minutes,
      _minimum,
      _price;
  late final String? _uid;
  String? _category;
  final Set<String> _specialists = {};
  bool _quote = false, _active = false, _saving = false, _uncertain = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid;
    final row = widget.row;
    final details = row?['details'] as Map<String, dynamic>? ?? {};
    _name = TextEditingController(text: row?['name'] as String? ?? '');
    _description = TextEditingController(
      text: row?['description'] as String? ?? '',
    );
    _minutes = TextEditingController(
      text: row?['duration_minutes']?.toString() ?? '60',
    );
    _minimum = TextEditingController(
      text: details['duration_min_minutes']?.toString() ?? '',
    );
    _quote = row?['price_mode'] == 'quote';
    final cents =
        (_quote ? details['starting_price_cents'] : row?['price_cents'])
            as num?;
    _price = TextEditingController(
      text: cents == null ? '' : (cents / 100).toStringAsFixed(2),
    );
    _active = row?['active'] == true;
    _category = row?['category_id'] as String?;
    for (final entry in (row?['specialist_services'] as List? ?? [])) {
      _specialists.add(entry['specialist_id'] as String);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _minutes, _minimum, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _cents(String value) {
    final text = value.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    return int.parse(parts[0]) * 100 +
        int.parse(parts.length == 1 ? '0' : parts[1].padRight(2, '0'));
  }

  Future<void> _save() async {
    if (_saving || _uncertain || !_form.currentState!.validate()) return;
    if (_uid == null || FirebaseAuth.instance.currentUser?.uid != _uid) {
      setState(() => _error = 'La cuenta cambió. Cierra este formulario.');
      return;
    }
    if (_active &&
        !widget.catalog.specialists.any(
          (s) => s['active'] == true && _specialists.contains(s['id']),
        )) {
      setState(() => _error = 'Selecciona al menos un especialista activo.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Supabase.instance.client
          .rpc(
            'ocean_admin_save_service',
            params: {
              'p_id': widget.row?['id'],
              'p_name': _name.text.trim(),
              'p_description': _description.text.trim(),
              'p_category': _category,
              'p_minutes': int.parse(_minutes.text),
              'p_minimum_minutes': int.tryParse(_minimum.text),
              'p_quote': _quote,
              'p_price_cents': _cents(_price.text),
              'p_active': _active,
              'p_specialists': _specialists.toList(),
            },
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        // Ante una respuesta ambigua, comprobar el catálogo evita duplicar altas.
        _uncertain = e is! PostgrestException;
        _error = _uncertain
            ? 'No pudimos confirmar el resultado. Vuelve al panel y actualiza la lista antes de repetir el cambio.'
            : adminErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sameUser =
        ref.watch(adminIdentityProvider).asData?.value?.uid == _uid;
    final allowed =
        sameUser && ref.watch(adminRoleProvider).asData?.value != null;
    final disabled = _saving || _uncertain || !allowed;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.row == null ? 'Crear servicio' : 'Editar servicio',
          ),
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  if (!allowed)
                    const Text(
                      'Comprobando permisos. Si tu cuenta cambió, vuelve al panel.',
                    ),
                  TextFormField(
                    controller: _name,
                    enabled: !disabled,
                    maxLength: 150,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Escribe el nombre.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Categoría'),
                    items: [
                      for (final c in widget.catalog.categories)
                        DropdownMenuItem(
                          value: c['id'] as String,
                          child: Text(c['name'] as String),
                        ),
                    ],
                    onChanged: disabled
                        ? null
                        : (v) => setState(() => _category = v),
                    validator: (v) =>
                        v == null ? 'Selecciona una categoría.' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _description,
                    enabled: !disabled,
                    maxLines: 4,
                    maxLength: 5000,
                    decoration: const InputDecoration(labelText: 'Descripción'),
                  ),
                  TextFormField(
                    controller: _minutes,
                    enabled: !disabled,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Duración / duración máxima (minutos)',
                      helperText:
                          'Este tiempo completo se usa para la disponibilidad.',
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return n == null || n < 5 || n > 720
                          ? 'Entre 5 y 720 minutos.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _minimum,
                    enabled: !disabled,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Duración mínima (opcional)',
                      helperText:
                          'Solo si el servicio tiene un rango de duración.',
                    ),
                    validator: (v) {
                      if (v == null || v.isEmpty) return null;
                      final n = int.tryParse(v);
                      return n == null ||
                              n < 5 ||
                              n > (int.tryParse(_minutes.text) ?? 0)
                          ? 'Debe estar entre 5 y la duración máxima.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Precio desde'),
                    subtitle: const Text(
                      'El importe final depende de la evaluación.',
                    ),
                    value: _quote,
                    onChanged: disabled
                        ? null
                        : (v) => setState(() => _quote = v),
                  ),
                  TextFormField(
                    controller: _price,
                    enabled: !disabled,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _quote ? 'Precio inicial' : 'Precio fijo',
                      prefixText: 'S/ ',
                    ),
                    validator: (v) {
                      final n = _cents(v ?? '');
                      return n == null || n > 100000000
                          ? 'Escribe un precio válido con hasta 2 decimales.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Especialistas que realizan el servicio',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in widget.catalog.specialists)
                        FilterChip(
                          label: Text(
                            '${s['display_name']}${s['active'] == true ? '' : ' (inactivo)'}',
                          ),
                          selected: _specialists.contains(s['id']),
                          onSelected:
                              disabled ||
                                  (s['active'] != true &&
                                      !_specialists.contains(s['id']))
                              ? null
                              : (v) => setState(() {
                                  if (v) {
                                    _specialists.add(s['id'] as String);
                                  } else {
                                    _specialists.remove(s['id']);
                                  }
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Publicado en el catálogo'),
                    subtitle: const Text(
                      'La disponibilidad depende también del horario de cada especialista.',
                    ),
                    value: _active,
                    onChanged: disabled
                        ? null
                        : (v) => setState(() => _active = v),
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
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: disabled ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Guardando…' : 'Guardar servicio'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Deliberately reads only the first upcoming page from the existing authorized
// admin RPC. This preview is not a financial report or a count of all bookings.
final _adminUpcomingProvider = FutureProvider.autoDispose<List<AgendaItem>>((ref) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final role = await ref.watch(adminRoleProvider.future);
  if (uid == null || (role != 'owner' && role != 'manager')) {
    throw StateError('Acceso administrativo restringido.');
  }
  await ref.watch(apiSessionProvider.future);
  if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('La sesión cambió.');
  final result = await Supabase.instance.client.rpc('ocean_citas_list', params: {
    'p_admin': true, 'p_history': false, 'p_offset': 0,
  }).timeout(const Duration(seconds: 25));
  if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('La sesión cambió.');
  return (result as List).take(20)
      .map((r) => AgendaItem.admin(Map<String, dynamic>.from(r as Map))).toList();
});

class _AdminDashboard extends ConsumerWidget {
  const _AdminDashboard();

  void _refresh(WidgetRef ref) {
    ref.invalidate(adminRoleProvider);
    ref.invalidate(adminCatalogProvider);
    ref.invalidate(_adminUpcomingProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(adminRoleProvider);
    final identity = ref.watch(adminIdentityProvider).asData?.value;
    if (identity == null || identity.uid != FirebaseAuth.instance.currentUser?.uid) {
      return Scaffold(appBar: AppBar(title: const Text('Ocean · Administración')),
        body: const Center(child: Text('Verificando sesión…')));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ocean · Administración'),
        actions: [IconButton(tooltip: 'Actualizar panel', onPressed: () => _refresh(ref),
          icon: const Icon(Icons.refresh))],
      ),
      body: role.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: TextButton(
          onPressed: () => _refresh(ref), child: const Text('Reintentar acceso'))),
        data: (value) {
          if (value != 'owner' && value != 'manager') {
            return const Center(child: Text('Esta cuenta no tiene acceso.'));
          }
          final catalog = ref.watch(adminCatalogProvider);
          final overview = ref.watch(_adminUpcomingProvider);
          return SafeArea(child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1320),
              child: RefreshIndicator(
                onRefresh: () async {
                  _refresh(ref);
                  try { await ref.read(_adminUpcomingProvider.future); } catch (_) {}
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF42253F), Color(0xFF76546F)]),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(value == 'owner' ? 'PROPIETARIO · ACCESO GENERAL' : 'ADMINISTRACIÓN · GESTIÓN',
                          style: const TextStyle(color: Color(0xFFF3DCEB), fontSize: 12, letterSpacing: 1.3, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 8),
                        const Text('Tu spa, bajo control.', style: TextStyle(color: Colors.white,
                          fontSize: 28, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 8),
                        const Text('Organiza reservas, equipo, catálogo y promociones desde un solo lugar.',
                          style: TextStyle(color: Colors.white, height: 1.4)),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Text('Estado del negocio', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    catalog.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (e, s) => Card(child: ListTile(
                        title: const Text('No se pudo consultar el catálogo'),
                        trailing: IconButton(tooltip: 'Reintentar', onPressed: () => ref.invalidate(adminCatalogProvider), icon: const Icon(Icons.refresh)))),
                      data: (data) {
                        final activeServices = data.services.where((row) => row['active'] == true).length;
                        final activeTeam = data.specialists.where((row) => row['active'] == true).length;
                        return LayoutBuilder(builder: (_, c) {
                          final columns = c.maxWidth >= 720 ? 4 : 2;
                          final width = (c.maxWidth - (columns - 1) * 10) / columns;
                          return Wrap(spacing: 10, runSpacing: 10, children: [
                            _stat(width, 'Servicios publicados', activeServices, Icons.spa_outlined),
                            _stat(width, 'Servicios ocultos', data.services.length - activeServices, Icons.visibility_off_outlined),
                            _stat(width, 'Especialistas activos', activeTeam, Icons.groups_outlined),
                            _stat(width, 'Categorías', data.categories.length, Icons.category_outlined),
                          ]);
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    Text('Gestión del spa', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    LayoutBuilder(builder: (_, c) {
                      final columns = c.maxWidth >= 1020 ? 3 : c.maxWidth >= 620 ? 2 : 1;
                      final width = (c.maxWidth - (columns - 1) * 12) / columns;
                      return Wrap(spacing: 12, runSpacing: 12, children: [
                        _module(width, Icons.event_note_outlined, 'Reservas y pagos',
                          'Gestiona citas, cotizaciones, cancelaciones, pagos registrados y atención.',
                          const AppointmentsButton(admin: true)),
                        if (oceanAdminDailyAgenda)
                          _module(width, Icons.today_outlined, 'Agenda diaria completa',
                            'Todas las citas por fecha, especialistas y estados reales de pago.',
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => const OperatorAgendaScreen(admin: true))),
                              icon: const Icon(Icons.calendar_month_outlined), label: const Text('Abrir agenda diaria'))),
                        _module(width, Icons.account_balance_wallet_outlined, 'Ingresos registrados',
                          'Consulta pagos capturados y devoluciones por fecha y sede, sin realizar cobros.',
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => const AdminIncomeScreen())),
                            icon: const Icon(Icons.receipt_long_outlined), label: const Text('Ver reporte diario'))),
                        _module(width, Icons.spa_outlined, 'Catálogo y precios',
                          'Crea servicios, cambia duración, precios, especialistas y visibilidad.',
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => const AdminServicesScreen())),
                            icon: const Icon(Icons.edit_outlined), label: const Text('Administrar servicios'))),
                        _module(width, Icons.calendar_month_outlined, 'Equipo y horarios',
                          'Controla especialistas, turnos y periodos no disponibles.', const AdminAgendaButton()),
                        if (oceanOperatorRoles && value == 'owner')
                          _module(width, Icons.admin_panel_settings_outlined, 'Roles y permisos',
                            'Vincula o revoca cuentas de recepción y especialistas sin hacerlas administradoras.',
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => const OperatorAdminScreen())),
                              icon: const Icon(Icons.manage_accounts_outlined),
                              label: const Text('Gestionar perfiles'))),
                        _module(width, Icons.campaign_outlined, 'Promociones inteligentes',
                          'Prepara campañas por temporada, consulta sugerencias y reutiliza descuentos.',
                          const AdminCampaignButton()),
                        _module(width, Icons.photo_library_outlined, 'Portadas y fotos',
                          'Gestiona las imágenes de los servicios en el catálogo.',
                          const AdminInitialPhotosButton()),
                        _module(width, Icons.place_outlined, 'Configuración del local',
                          'Actualiza dirección y ubicación para tus clientes.', const AdminLocationButton()),
                      ]);
                    }),
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(child: Text('Vista operativa', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
                      IconButton(tooltip: 'Actualizar próximas citas', icon: const Icon(Icons.refresh),
                        onPressed: () => ref.invalidate(_adminUpcomingProvider)),
                    ]),
                    const Text('Primer bloque de hasta 20 citas próximas. Para consultar y administrar el historial completo, abre Reservas y pagos.'),
                    const SizedBox(height: 12),
                    overview.when(
                      skipLoadingOnReload: false,
                      loading: () => const LinearProgressIndicator(),
                      error: (e,s) => Card(child: ListTile(title: const Text('No pudimos consultar las reservas.'),
                        trailing: IconButton(tooltip: 'Reintentar', icon: const Icon(Icons.refresh),
                          onPressed: () => ref.invalidate(_adminUpcomingProvider)))),
                      data: (items) => AgendaDashboard(
                        key: ValueKey('admin-$value-${FirebaseAuth.instance.currentUser?.uid}'),
                        items: items, scope: 'Resumen de las reservas cargadas · no representa todo el historial',
                        showFinancial: true, showDates: true),
                    ),
                  ],
                ),
              ),
            ),
          ));
        },
      ),
    );
  }

  Widget _stat(double width, String title, int value, IconData icon) => SizedBox(
    width: width,
    child: Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE7DEE5))),
      child: Padding(padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: const Color(0xFF76546F)),
          const SizedBox(height: 8),
          Text('$value', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Color(0xFF52324F))),
          Text(title, style: const TextStyle(color: Color(0xFF746874))),
        ]),
      ),
    ),
  );

  Widget _module(double width, IconData icon, String title, String subtitle, Widget action) =>
    SizedBox(width: width, child: Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE7DEE5))),
      child: Padding(padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: const Color(0xFF76546F)),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 10),
          Text(subtitle, style: const TextStyle(color: Color(0xFF746874), height: 1.4)),
          const SizedBox(height: 14),
          action,
        ]),
      ),
    ));
}
