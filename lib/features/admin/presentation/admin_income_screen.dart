import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../data/admin_catalog.dart';
import '../operators/agenda_dashboard_model.dart';

typedef _DayQuery = ({String uid, String location, String day});

class _Income {
  const _Income(this.count, this.netCents);
  final int count, netCents;
  static int _int(dynamic value) {
    final n = value is int ? value : value is String ? int.tryParse(value) : null;
    if (n == null) throw const FormatException('Importe inválido');
    return n;
  }
  factory _Income.fromRow(Map row) =>
      _Income(_int(row['payment_count']), _int(row['net_cents']));
}

Future<void> _requireAdmin(Ref ref, String uid) async {
  final role = await ref.watch(adminRoleProvider.future);
  await ref.watch(apiSessionProvider.future);
  if ((role != 'owner' && role != 'manager') ||
      FirebaseAuth.instance.currentUser?.uid != uid ||
      FirebaseAuth.instance.currentUser?.emailVerified != true) {
    throw StateError('Acceso administrativo restringido.');
  }
}

final _incomeLocations = FutureProvider.autoDispose.family<List<Map<String,dynamic>>, String>((ref, uid) async {
  await _requireAdmin(ref, uid);
  final rows = await Supabase.instance.client.from('locations')
      .select('id,name,timezone,active').order('name')
      .timeout(const Duration(seconds: 20));
  if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('La sesión cambió.');
  return rows;
});

final _incomeReport = FutureProvider.autoDispose.family<_Income, _DayQuery>((ref, q) async {
  await _requireAdmin(ref, q.uid);
  final rows = await Supabase.instance.client.rpc('daily_income',
    params: {'p_day': q.day, 'p_location': q.location})
    .timeout(const Duration(seconds: 25));
  if (FirebaseAuth.instance.currentUser?.uid != q.uid) throw StateError('La sesión cambió.');
  if (rows is! List || rows.length != 1 || rows.first is! Map) {
    throw const FormatException('Respuesta sin confirmar');
  }
  return _Income.fromRow(rows.first as Map);
});

String _iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';

class AdminIncomeScreen extends ConsumerStatefulWidget {
  const AdminIncomeScreen({super.key});
  @override
  ConsumerState<AdminIncomeScreen> createState() => _AdminIncomeState();
}

class _AdminIncomeState extends ConsumerState<AdminIncomeScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  DateTime _day = limaDate(DateTime.now());
  String? _location;

  Future<void> _date() async {
    final today = limaDate(DateTime.now());
    final selected = await showDatePicker(context: context, initialDate: _day,
      firstDate: DateTime(2020), lastDate: today);
    if (mounted && selected != null) setState(() => _day = selected);
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(adminRoleProvider).asData?.value;
    final identity = ref.watch(adminIdentityProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Ingresos registrados')),
      body: _uid == null || identity?.uid != _uid ||
          FirebaseAuth.instance.currentUser?.uid != _uid ||
          (role != 'owner' && role != 'manager')
        ? const Center(child: Text('Acceso administrativo restringido o en verificación.'))
        : ref.watch(_incomeLocations(_uid!)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e,s) => Center(child: TextButton(onPressed: () => ref.invalidate(_incomeLocations(_uid!)),
            child: const Text('Reintentar consulta de sedes'))),
          data: (locations) {
            if (locations.isEmpty) return const Center(child: Text('No hay sedes disponibles.'));
            final location = locations.any((r) => r['id'] == _location)
                ? _location! : locations.first['id'] as String;
            final selected = locations.firstWhere((r) => r['id'] == location);
            final query = (uid: _uid!, location: location, day: _iso(_day));
            final report = ref.watch(_incomeReport(query));
            return SafeArea(child: Align(alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Reporte diario', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('Consulta los pagos capturados en la fecha seleccionada. No realiza cobros.'),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    key: ValueKey(location), initialValue: location, isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sede', border: OutlineInputBorder()),
                    items: [for (final r in locations) DropdownMenuItem<String>(
                      value: r['id'] as String,
                      child: Text('${r['name']}${r['active'] == true ? '' : ' (inactiva)'}', overflow: TextOverflow.ellipsis))],
                    onChanged: (v) => setState(() => _location = v),
                  ),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    OutlinedButton.icon(onPressed: _date, icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(agendaDateLabel(_day))),
                    TextButton(onPressed: () => setState(() => _day = limaDate(DateTime.now())), child: const Text('Hoy')),
                    IconButton(tooltip: 'Actualizar reporte', onPressed: () => ref.invalidate(_incomeReport(query)), icon: const Icon(Icons.refresh)),
                  ]),
                  Text('Fecha de la sede · ${selected['timezone'] ?? 'Hora local'}'),
                  const SizedBox(height: 16),
                  report.when(
                    skipLoadingOnReload: false,
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e,s) => Card(child: ListTile(title: const Text('No se pudo confirmar el reporte.'),
                      subtitle: const Text('No se mostrarán importes hasta obtener una respuesta válida.'),
                      trailing: IconButton(tooltip: 'Reintentar', onPressed: () => ref.invalidate(_incomeReport(query)), icon: const Icon(Icons.refresh)))),
                    data: (data) => LayoutBuilder(builder: (_, c) {
                      final width = c.maxWidth >= 600 ? (c.maxWidth - 12) / 2 : c.maxWidth;
                      return Wrap(spacing: 12, runSpacing: 12, children: [
                        _metric(width, Icons.receipt_long_outlined, 'Registros de pago', '${data.count}'),
                        _metric(width, Icons.account_balance_wallet_outlined, 'Importe neto registrado', 'S/ ${(data.netCents / 100).toStringAsFixed(2)}'),
                      ]);
                    }),
                  ),
                  const SizedBox(height: 14),
                  const Card(child: Padding(padding: EdgeInsets.all(16), child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Cómo interpretar el importe', style: TextStyle(fontWeight: FontWeight.w700)),
                      SizedBox(height: 6),
                      Text('Suma de pagos capturados en la fecha elegida, menos devoluciones registradas para esos pagos hasta el momento de la consulta. No incluye cotizaciones, reservas sin pago ni cobros autorizados todavía no capturados. Un pago agrupado puede contener varios registros. No equivale a liquidación bancaria ni a una declaración tributaria.'),
                    ],
                  ))),
                ]),
              ),
            ));
          },
        ),
    );
  }

  Widget _metric(double width, IconData icon, String label, String value) =>
      SizedBox(width: width, child: Card(
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE7DEE5))),
        child: Padding(padding: const EdgeInsets.all(20), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: const Color(0xFF76546F)),
            const SizedBox(height: 12),
            Text(label, style: const TextStyle(color: Color(0xFF746874))),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(color: Color(0xFF52324F), fontSize: 27, fontWeight: FontWeight.w700)),
          ],
        )),
      ));
}
