import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as firebase;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/admin_catalog.dart';

final _db = Supabase.instance.client;
String _error(Object e) {
  if (e is PostgrestException) {
    if (e.code == '22023') {
      return e.message;
    }
    if (e.code == '42501') {
      return 'Tu cuenta no tiene permiso para esta operacion.';
    }
    if (e.code == 'PGRST202') {
      return 'La API no encuentra las funciones de agenda. Revisa 01_admin_agenda.sql.';
    }
  }
  if (e is StateError) {
    return e.message;
  }
  return 'No pudimos confirmar la operacion. Actualiza la lista antes de reintentar.';
}

void _account(String? uid) {
  if (uid == null || firebase.FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('La cuenta cambio. Vuelve a iniciar sesion.');
  }
}

const _days = [
  'Lunes',
  'Martes',
  'Miercoles',
  'Jueves',
  'Viernes',
  'Sabado',
  'Domingo',
];
String _clock(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';
int _minutes(String time) {
  final p = time.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

class AdminAgendaButton extends StatelessWidget {
  const AdminAgendaButton({super.key});
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const _AgendaScreen())),
    icon: const Icon(Icons.calendar_month_outlined),
    label: const Text('Especialistas y horarios'),
  );
}

class _AgendaScreen extends ConsumerStatefulWidget {
  const _AgendaScreen();
  @override
  ConsumerState<_AgendaScreen> createState() => _AgendaState();
}

class _AgendaState extends ConsumerState<_AgendaScreen> {
  List<Map<String, dynamic>> _people = [];
  bool _loading = true;
  String? _message;
  late final String? _uid;
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      _account(_uid);
      final rows = await _db
          .from('specialists')
          .select('*,locations(name)')
          .order('display_name')
          .timeout(const Duration(seconds: 30));
      _account(_uid);
      if (mounted) {
        setState(() => _people = rows);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _edit(Map<String, dynamic>? row) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _SpecialistEditor(row: row)),
    );
    if (mounted) {
      ref.invalidate(adminCatalogProvider);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider);
    final same = ref.watch(adminIdentityProvider).asData?.value?.uid == _uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Especialistas y horarios'),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            tooltip: 'Actualizar',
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
                  'Organiza el equipo',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Edita sus servicios, turnos semanales y ausencias. Desactivar conserva el historial.',
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _edit(null),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Crear especialista'),
                ),
                if (_loading) const LinearProgressIndicator(),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(_message!),
                  ),
                for (final p in _people)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        p['active'] == true
                            ? Icons.person_outline
                            : Icons.person_off_outlined,
                      ),
                      title: Text(p['display_name'] as String),
                      subtitle: Text(
                        '${(p['locations'] as Map?)?['name'] ?? ''} · ${p['active'] == true ? 'Activo' : 'Inactivo'}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _edit(p),
                    ),
                  ),
                if (!_loading && _people.isEmpty && _message == null)
                  const Text('Todavia no hay especialistas.'),
              ],
            ),
    );
  }
}

class _Shift {
  _Shift(this.day, this.start, this.end);
  final int day;
  int start, end;
  Map<String, dynamic> toJson() => {
    'day': day,
    'opens': _clock(start),
    'closes': _clock(end),
  };
}

class _SpecialistEditor extends ConsumerStatefulWidget {
  const _SpecialistEditor({this.row});
  final Map<String, dynamic>? row;
  @override
  ConsumerState<_SpecialistEditor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_SpecialistEditor> {
  late final TextEditingController _name;
  late final String? _uid;
  String? _id, _location, _message;
  bool _active = true, _loading = true, _busy = false, _ready = false;
  List<Map<String, dynamic>> _locations = [], _services = [];
  final _chosen = <String>{};
  final _shifts = <_Shift>[];
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    _id = widget.row?['id'] as String?;
    _location = widget.row?['location_id'] as String?;
    _name = TextEditingController(
      text: widget.row?['display_name'] as String? ?? '',
    );
    _active = widget.row?['active'] as bool? ?? true;
    unawaited(_load());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      _account(_uid);
      final data = await Future.wait([
        _db.from('locations').select('id,name,active,timezone').order('name'),
        _db.from('services').select('id,name,active').order('name'),
      ]).timeout(const Duration(seconds: 30));
      final assignments = _id == null
          ? <Map<String, dynamic>>[]
          : await _db
                .from('specialist_services')
                .select('service_id')
                .eq('specialist_id', _id!)
                .timeout(const Duration(seconds: 30));
      final hours = _id == null
          ? <Map<String, dynamic>>[]
          : await _db
                .from('weekly_hours')
                .select()
                .eq('specialist_id', _id!)
                .order('iso_dow')
                .order('opens')
                .timeout(const Duration(seconds: 30));
      _account(_uid);
      if (!mounted) {
        return;
      }
      setState(() {
        _locations = data[0];
        _services = data[1];
        _ready = true;
        if (_location == null &&
            _locations.where((l) => l['active'] == true).length == 1) {
          _location =
              _locations.firstWhere((l) => l['active'] == true)['id'] as String;
        }
        _chosen.clear();
        _chosen.addAll(assignments.map((a) => a['service_id'] as String));
        _shifts.clear();
        _shifts.addAll(
          hours.map(
            (h) => _Shift(
              h['iso_dow'] as int,
              _minutes(h['opens'] as String),
              _minutes(h['closes'] as String),
            ),
          ),
        );
      });
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _time(_Shift s, bool start) async {
    final value = start ? s.start : s.end;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: value ~/ 60, minute: value % 60),
    );
    if (mounted && t != null) {
      setState(() {
        if (start) {
          s.start = t.hour * 60 + t.minute;
        } else {
          s.end = t.hour * 60 + t.minute;
        }
      });
    }
  }

  Future<void> _save() async {
    if (_busy || _loading || !_ready) {
      return;
    }
    if (_name.text.trim().isEmpty || _location == null) {
      setState(() => _message = 'Completa el nombre y selecciona el local.');
      return;
    }
    if (_shifts.any((s) => s.start >= s.end)) {
      setState(
        () => _message = 'La hora de cierre debe ser posterior a la apertura.',
      );
      return;
    }
    for (final a in _shifts) {
      if (_shifts.any(
        (b) =>
            !identical(a, b) &&
            a.day == b.day &&
            a.start < b.end &&
            b.start < a.end,
      )) {
        setState(
          () => _message = 'Hay turnos que se cruzan. Revisa el horario.',
        );
        return;
      }
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _account(_uid);
      final saved = await _db
          .rpc(
            'ocean_admin_save_specialist',
            params: {
              'p_id': _id,
              'p_name': _name.text.trim(),
              'p_location': _location,
              'p_active': _active,
              'p_services': _chosen.toList(),
              'p_hours': _shifts.map((s) => s.toJson()).toList(),
            },
          )
          .timeout(const Duration(seconds: 35));
      _account(_uid);
      if (mounted) {
        setState(() => _id = saved as String);
        ref.invalidate(adminCatalogProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Especialista y horarios guardados.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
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
        appBar: AppBar(
          title: Text(
            _id == null ? 'Crear especialista' : 'Editar especialista',
          ),
        ),
        body: !same || role.asData?.value == null
            ? const Center(child: Text('Comprobando permisos...'))
            : _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextField(
                    controller: _name,
                    enabled: !_busy,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Nombre'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _location,
                    decoration: const InputDecoration(labelText: 'Local'),
                    items: _locations
                        .map(
                          (l) => DropdownMenuItem(
                            value: l['id'] as String,
                            child: Text(
                              '${l['name']}${l['active'] == true ? '' : ' (inactivo)'}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _location = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Especialista activo'),
                    value: _active,
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _active = v),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Servicios que realiza',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final s in _services)
                        FilterChip(
                          label: Text(
                            '${s['name']}${s['active'] == true ? '' : ' (oculto)'}',
                          ),
                          selected: _chosen.contains(s['id']),
                          onSelected: _busy
                              ? null
                              : (v) => setState(() {
                                  if (v) {
                                    _chosen.add(s['id'] as String);
                                  } else {
                                    _chosen.remove(s['id']);
                                  }
                                }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Horario semanal',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  const Text(
                    'Hora del local. Para un descanso, separa la manana y la tarde en dos turnos. Sin turnos = no atiende ese dia.',
                  ),
                  for (var day = 1; day <= 7; day++)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _days[day - 1],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Agregar turno',
                                  onPressed: _busy
                                      ? null
                                      : () => setState(
                                          () => _shifts.add(
                                            _Shift(day, 9 * 60, 18 * 60),
                                          ),
                                        ),
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                            if (!_shifts.any((s) => s.day == day))
                              const Text('No atiende'),
                            for (final s in _shifts.where((s) => s.day == day))
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _time(s, true),
                                      child: Text(_clock(s.start)),
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    child: Text('a'),
                                  ),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _time(s, false),
                                      child: Text(_clock(s.end)),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Quitar turno',
                                    onPressed: _busy
                                        ? null
                                        : () =>
                                              setState(() => _shifts.remove(s)),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (_chosen.isEmpty || _shifts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Sin servicios asignados o sin turnos, no se ofreceran horarios para este especialista.',
                      ),
                    ),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _message!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (!_ready)
                    TextButton(
                      onPressed: _load,
                      child: const Text('Reintentar carga'),
                    ),
                  FilledButton.icon(
                    onPressed: _busy || !_ready ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      _busy
                          ? 'Guardando...'
                          : 'Guardar especialista y horarios',
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy || _id == null
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _TimeOffScreen(id: _id!, name: _name.text),
                            ),
                          ),
                    icon: const Icon(Icons.event_busy),
                    label: const Text('Ausencias y bloqueos'),
                  ),
                  if (_id == null)
                    const Text(
                      'Guarda el especialista para agregar ausencias.',
                    ),
                ],
              ),
      ),
    );
  }
}

DateTime _peru(DateTime value) =>
    value.toUtc().subtract(const Duration(hours: 5));
String _stamp(DateTime value) {
  final p = _peru(value);
  return '${p.day.toString().padLeft(2, '0')}/${p.month.toString().padLeft(2, '0')}/${p.year} ${_clock(p.hour * 60 + p.minute)}';
}

class _TimeOffScreen extends ConsumerStatefulWidget {
  const _TimeOffScreen({required this.id, required this.name});
  final String id, name;
  @override
  ConsumerState<_TimeOffScreen> createState() => _TimeOffState();
}

class _TimeOffState extends ConsumerState<_TimeOffScreen> {
  late final String? _uid;
  final _reason = TextEditingController();
  DateTime? _start, _end;
  List<Map<String, dynamic>> _rows = [];
  bool _busy = false, _loading = true;
  String? _message;
  @override
  void initState() {
    super.initState();
    _uid = firebase.FirebaseAuth.instance.currentUser?.uid;
    unawaited(_load());
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _account(_uid);
      final rows = await _db
          .from('time_off')
          .select()
          .eq('specialist_id', widget.id)
          .gt('ends_at', DateTime.now().toUtc().toIso8601String())
          .order('starts_at')
          .timeout(const Duration(seconds: 30));
      _account(_uid);
      if (mounted) {
        setState(() => _rows = rows);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pick(bool start) async {
    final now = _peru(DateTime.now());
    final previous = _peru((start ? _start : _end) ?? _start ?? DateTime.now());
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime(previous.year, previous.month, previous.day),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (!mounted || day == null) {
      return;
    }
    final hour = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: previous.hour, minute: previous.minute),
    );
    if (!mounted || hour == null) {
      return;
    }
    // Entrada explicitamente en hora de Peru, independiente de la zona del telefono.
    final value = DateTime.utc(
      day.year,
      day.month,
      day.day,
      hour.hour,
      hour.minute,
    ).add(const Duration(hours: 5));
    setState(() {
      if (start) {
        _start = value;
      } else {
        _end = value;
      }
    });
  }

  Future<void> _add() async {
    if (_busy) {
      return;
    }
    if (_start == null || _end == null || !_end!.isAfter(_start!)) {
      setState(
        () => _message = 'Elige inicio y fin; el fin debe ser posterior.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _account(_uid);
      await _db
          .rpc(
            'ocean_admin_add_time_off',
            params: {
              'p_specialist': widget.id,
              'p_start': _start!.toIso8601String(),
              'p_end': _end!.toIso8601String(),
              'p_reason': _reason.text.trim(),
            },
          )
          .timeout(const Duration(seconds: 30));
      _account(_uid);
      if (mounted) {
        setState(() {
          _start = null;
          _end = null;
          _reason.clear();
        });
      }
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _remove(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Quitar bloqueo'),
        content: const Text(
          'Este intervalo podra volver a ofrecerse si el horario y las citas lo permiten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      _account(_uid);
      final deleted = await _db
          .from('time_off')
          .delete()
          .eq('id', row['id'])
          .eq('specialist_id', widget.id)
          .select('id')
          .timeout(const Duration(seconds: 30));
      if (deleted.isEmpty) {
        throw StateError('No se pudo quitar el bloqueo. Actualiza la lista.');
      }
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _message = _error(e));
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
        appBar: AppBar(
          title: const Text('Ausencias y bloqueos'),
          actions: [
            IconButton(
              onPressed: _busy ? null : _load,
              tooltip: 'Actualizar',
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: !same || role.asData?.value == null
            ? const Center(child: Text('Comprobando permisos...'))
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    widget.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Hora de Peru. Bloquea vacaciones, permisos o una pausa excepcional. No cancela citas.',
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _pick(true),
                    child: Text(
                      _start == null ? 'Elegir inicio' : _stamp(_start!),
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _pick(false),
                    child: Text(_end == null ? 'Elegir fin' : _stamp(_end!)),
                  ),
                  TextField(
                    controller: _reason,
                    enabled: !_busy,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Motivo (opcional)',
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _busy ? null : _add,
                    icon: const Icon(Icons.event_busy),
                    label: const Text('Guardar bloqueo'),
                  ),
                  if (_busy || _loading) const LinearProgressIndicator(),
                  if (_message != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _message!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  const Text(
                    'Bloqueos vigentes y proximos',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  for (final r in _rows)
                    Card(
                      child: ListTile(
                        title: Text(
                          '${_stamp(DateTime.parse(r['starts_at'] as String))}\na ${_stamp(DateTime.parse(r['ends_at'] as String))}',
                        ),
                        subtitle: Text(r['reason'] as String),
                        trailing: IconButton(
                          tooltip: 'Quitar bloqueo',
                          onPressed: _busy ? null : () => _remove(r),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ),
                  if (!_loading && _rows.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No hay bloqueos proximos.'),
                    ),
                ],
              ),
      ),
    );
  }
}
