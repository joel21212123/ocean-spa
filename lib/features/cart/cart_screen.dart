import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appointments/presentation/appointments_screen.dart';
import '../auth/presentation/controllers/ctrl_api_session.dart';
import '../catalog/data/catalog_service.dart';
import '../catalog/presentation/widgets/booking_summary.dart';
import '../catalog/presentation/widgets/service_availability.dart';
import '../profile/data/customer_profile.dart';
import '../profile/presentation/profile_screen.dart';
import '../reminders/appointment_reminders.dart';
import 'cart_planner.dart';
import 'group_receipt_screen.dart';

const oceanGroupBooking = bool.fromEnvironment('OCEAN_GROUP_BOOKING');

final oceanCartProvider = NotifierProvider<OceanCart, List<CartLine>>(OceanCart.new);

class OceanCart extends Notifier<List<CartLine>> {
  String? _uid;
  int _sequence = 0;
  @override
  List<CartLine> build() {
    _uid = ref.watch(bookingIdentityProvider).asData?.value;
    return [];
  }

  bool add(CatalogItem item) {
    if (_uid == null || FirebaseAuth.instance.currentUser?.uid != _uid ||
        state.length >= 8) {
      return false;
    }
    state = [...state, CartLine(++_sequence, item)];
    return true;
  }

  void remove(int key) {
    if (FirebaseAuth.instance.currentUser?.uid == _uid) {
      state = state.where((line) => line.key != key).toList();
    }
  }

  void move(int key, int delta) {
    if (FirebaseAuth.instance.currentUser?.uid != _uid) return;
    final result = state.toList();
    final index = result.indexWhere((line) => line.key == key);
    final target = index + delta;
    if (index < 0 || target < 0 || target >= result.length) return;
    final line = result.removeAt(index);
    result.insert(target, line);
    state = result;
  }
}

String _dateKey(DateTime date) =>
    "${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}";
DateTime _today() {
  final d = DateTime.now().toUtc().subtract(const Duration(hours: 5));
  return DateTime(d.year, d.month, d.day);
}

String _requestId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final h = bytes.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0,8)}-${h.substring(8,12)}-${h.substring(12,16)}-${h.substring(16,20)}-${h.substring(20)}';
}

class OceanCartButton extends ConsumerWidget {
  const OceanCartButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(oceanCartProvider);
    return IconButton(
      tooltip: 'Carrito (${lines.length})',
      icon: Badge(
        isLabelVisible: lines.isNotEmpty,
        label: Text('${lines.length}'),
        child: const Icon(Icons.shopping_bag_outlined),
      ),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OceanCartScreen()),
      ),
    );
  }
}

class OceanCartScreen extends ConsumerStatefulWidget {
  const OceanCartScreen({super.key});
  @override
  ConsumerState<OceanCartScreen> createState() => _OceanCartScreenState();
}

class _OceanCartScreenState extends ConsumerState<OceanCartScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  DateTime _date = _today();
  bool _group = true, _busy = false;
  String? _message, _loadedKey, _request, _uncertainPlan;
  List<List<PlannedService>> _plans = [];
  List<PlannedService>? _selected;
  List<String>? _recorded;
  List<PlannedService>? _recordedPlan;

  bool get _sameUser => _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;
  String _signature(List<CartLine> lines) =>
      '${_dateKey(_date)}:${lines.map((line) => line.key).join(',')}';

  void _resetOptions() {
    _plans = [];
    _selected = null;
    _loadedKey = null;
    _request = null;
    _message = null;
  }

  Future<void> _chooseDate() async {
    final today = _today();
    final date = await showDatePicker(context: context,
      initialDate: _date.isBefore(today) ? today : _date,
      firstDate: today, lastDate: today.add(const Duration(days: 90)));
    if (!mounted || date == null) return;
    setState(() { _date = date; _resetOptions(); });
  }

  Future<void> _find(List<CartLine> lines) async {
    if (_busy || !_sameUser || cartTotal(lines) == null || lines.length < 2) return;
    final key = _signature(lines);
    setState(() { _busy = true; _resetOptions(); });
    try {
      await ref.read(apiSessionProvider.future);
      final result = <String, List<ServiceSlot>>{};
      final step = lines.every((line) => line.item.minutes % 5 == 0) ? 5 : 1;
      for (final id in lines.map((line) => line.item.id).toSet()) {
        if (!_sameUser || !mounted) return;
        final value = await Supabase.instance.client.rpc(
          oceanGroupBooking ? 'ocean_cart_availability' : 'get_service_availability',
          params: {'p_service': id, 'p_date': _dateKey(_date),
            if (oceanGroupBooking) 'p_step_minutes': step})
          .timeout(const Duration(seconds: 30));
        if (!_sameUser || !mounted) return;
        result[id] = (value as List).map((row) =>
          ServiceSlot.fromJson(Map<String,dynamic>.from(row as Map))).toList();
      }
      final plans = planCart(lines, result, now: DateTime.now());
      if (mounted && _sameUser && key == _signature(ref.read(oceanCartProvider))) {
        setState(() {
          _plans = plans;
          _loadedKey = key;
          _message = plans.isEmpty ? 'No hay una visita continua para ese día. Elige otra fecha o reserva por separado.' : null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'No pudimos consultar los horarios. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _individual(CartLine line) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => Scaffold(
      appBar: AppBar(title: Text(line.item.name)),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        ServiceAvailability(serviceId: line.item.id, onReview: (slot) {
          Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => BookingSummaryScreen(item: line.item, slot: slot,
              onBooked: () {
                if (mounted && _sameUser) ref.read(oceanCartProvider.notifier).remove(line.key);
              }),
          ));
        }),
      ])),
    )));
    if (mounted) setState(_resetOptions);
  }

  Future<void> _confirm(List<CartLine> lines) async {
    final plan = _selected;
    if (!oceanGroupBooking || !_sameUser || _busy || plan == null ||
        _loadedKey != _signature(lines) || cartTotal(lines) == null) {
      return;
    }
    final request = _request ??= _requestId();
    setState(() { _busy = true; _message = null; });
    bool submitted = false;
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted || !_sameUser) return;
      final profile = await CustomerProfiles.load(_uid!);
      if (!mounted || !_sameUser) return;
      if (profile == null) {
        await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) => const ProfileScreen(forBooking: true)));
        return;
      }
      submitted = true;
      final result = await Supabase.instance.client.rpc('ocean_reserve_group',
        params: {'p_request': request, 'p_items': [
          for (final step in plan) {
            'service': step.line.item.id,
            'specialist': step.slot.specialistId,
            'start': step.slot.timeKey,
            'location': step.slot.locationId,
            'minutes': step.line.item.minutes,
            'price': step.line.item.priceCents,
          },
        ]}).timeout(const Duration(seconds: 45));
      if (!mounted || !_sameUser) return;
      final ids = (result as List).cast<String>();
      if (ids.length != plan.length || ids.any((id) => id.isEmpty)) {
        throw const FormatException('Respuesta incompleta');
      }
      _recorded = ids;
      _recordedPlan = plan;
      for (final step in plan) {
        ref.read(oceanCartProvider.notifier).remove(step.line.key);
      }
      ref.invalidate(serviceAvailabilityProvider);
      setState(() { _uncertainPlan = null; _message = 'La agenda ha registrado todas las citas. El pago se realiza en el local.'; });
    } catch (e) {
      if (mounted) {
        setState(() {
          final definite = e is PostgrestException &&
            ['23P01','22023','42501','PGRST202','42883'].contains(e.code);
          if (submitted && !definite) {
            _uncertainPlan = request;
            _message = 'El resultado todavía es incierto. Consulta Mis citas. Si reintentas aquí, se reutiliza la misma solicitud.';
          } else {
            _uncertainPlan = null;
            _message = bookingError(e);
          }
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(oceanCartProvider);
    final total = cartTotal(lines);
    final signature = _signature(lines);
    final locked = _busy || _uncertainPlan != null;
    final ready = _loadedKey == signature;
    if (!_sameUser) {
      return Scaffold(appBar: AppBar(title: const Text('Carrito')),
        body: const Center(child: Text('La sesión cambió. Vuelve al inicio.')));
    }
    if (_recorded != null) {
      return Scaffold(appBar: AppBar(title: const Text('Visita registrada')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          const Icon(Icons.check_circle_outline, size: 60),
          Text(_message ?? 'Visita registrada'),
          for (var i=0;i<_recorded!.length;i++) ...[
            Text('${_recordedPlan![i].line.item.name}: ${_recorded![i]}'),
            AppointmentReminderButton(appointmentId: _recorded![i],
              startsAt: _recordedPlan![i].slot.startsAt,uid: _uid!),
          ],
          if (oceanGroupReceipts)
            FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(
              builder:(_)=>GroupReceiptScreen(appointmentId:_recorded!.first))),
              icon:const Icon(Icons.receipt_long_outlined),label:const Text('Ver resumen e importe de la visita')),
          const AppointmentsButton(),
          OutlinedButton(onPressed: () => Navigator.pop(context),child: const Text('Volver al catálogo')),
        ]));
    }
    return PopScope(canPop: !_busy, child: Scaffold(
      appBar: AppBar(title: const Text('Tu carrito')),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Organiza tu visita',style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Agrupa hasta 8 servicios o agenda cada uno por separado. El carrito no retiene horarios.'),
          const SizedBox(height: 16),
          if (lines.isEmpty) const Text('Añade servicios desde el catálogo.'),
          for (int i=0;i<lines.length;i++)
            Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                ListTile(contentPadding: EdgeInsets.zero, title: Text(lines[i].item.name),
                  subtitle: Text('${lines[i].item.priceLabel} · ${lines[i].item.durationLabel}'),
                  trailing: IconButton(tooltip:'Quitar',icon:const Icon(Icons.delete_outline),
                    onPressed:locked?null:(){ref.read(oceanCartProvider.notifier).remove(lines[i].key);setState(_resetOptions);})),
                Wrap(children: [
                  IconButton(tooltip:'Mover antes',onPressed:locked||i==0?null:(){
                    ref.read(oceanCartProvider.notifier).move(lines[i].key,-1);setState(_resetOptions);},icon: const Icon(Icons.arrow_upward)),
                  IconButton(tooltip:'Mover después',onPressed:locked||i==lines.length-1?null:(){
                    ref.read(oceanCartProvider.notifier).move(lines[i].key,1);setState(_resetOptions);},icon: const Icon(Icons.arrow_downward)),
                  if (!_group || lines.length==1)
                    TextButton(onPressed:locked?null:()=>_individual(lines[i]),child:const Text('Elegir horario y reservar'))
                ]),
              ]))),
          if (lines.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(total == null ? 'Hay servicios que requieren cotización individual.'
                : 'Total publicado: S/ ${(total/100).toStringAsFixed(2)}',
                style: Theme.of(context).textTheme.titleLarge),
            if (lines.length>1) ...[
              const SizedBox(height: 16),
              Wrap(spacing: 8,children:[
                ChoiceChip(label: const Text('Una visita'),selected:_group,onSelected:locked?null:(_)=>setState(()=>_group=true)),
                ChoiceChip(label: const Text('Por separado'),selected:!_group,onSelected:locked?null:(_)=>setState(()=>_group=false)),
              ]),
              if (_group && total != null) ...[
                OutlinedButton.icon(onPressed:locked?null:_chooseDate,icon:const Icon(Icons.calendar_month),label:Text('Fecha: ${_dateKey(_date)}')),
                FilledButton.icon(onPressed:locked?null:()=>_find(lines),icon:const Icon(Icons.search),label:const Text('Buscar visita disponible')),
                if (ready) for (final plan in _plans)
                  Card(child: ListTile(
                    selected: identical(plan,_selected),
                    leading:Icon(identical(plan,_selected)?Icons.check_circle:Icons.radio_button_unchecked),
                    title:Text('${plan.first.slot.startLabel} – ${plan.last.slot.endLabel}'),
                    subtitle:Text(plan.map((p)=>'${p.line.item.name} · ${p.slot.specialistName} · ${p.slot.startLabel}').join('\n')),
                    onTap:locked?null:()=>setState((){_selected=plan;_request=null;}),
                  )),
                if (_selected!=null && ready) ...[
                  if (!oceanGroupBooking)
                    const Text('Vista de planificación: la confirmación conjunta se habilitará después de validar el módulo del servidor. Puedes reservar por separado ahora.'),
                  if (oceanGroupBooking)
                    FilledButton(onPressed:_busy?null:()=>_confirm(lines),
                      child:Text(_uncertainPlan!=null?'Consultar o reintentar misma solicitud':'Confirmar visita y pagar en local')),
                ],
              ],
              if (_group && total == null)
                const Text('Selecciona Por separado para los servicios con precio variable.'),
            ],
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_message!=null) Padding(padding:const EdgeInsets.all(12),child:Text(_message!)),
          if (_uncertainPlan!=null) ...[
            const AppointmentsButton(),
            TextButton(onPressed:_busy?null:()=>Navigator.pop(context),child:const Text('Salir y comprobar Mis citas antes de reservar de nuevo')),
          ],
        ]),
      )),
    )));
  }
}
