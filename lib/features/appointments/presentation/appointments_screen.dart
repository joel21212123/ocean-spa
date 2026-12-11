import '../../payments/payment_screen.dart';
import '../../cart/group_receipt_screen.dart';
import 'dart:async';
import 'appointment_filters.dart';
import '../../reminders/appointment_reminders.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../../catalog/presentation/widgets/location_card.dart';
import '../../catalog/presentation/widgets/service_availability.dart';

final bookingIdentityProvider = StreamProvider.autoDispose<String?>(
  (ref) => FirebaseAuth.instance.authStateChanges().map((user) => user?.uid),
);

String bookingError(Object error) {
  if (error is TimeoutException) {
    return 'La conexión tardó demasiado. Actualiza Mis citas antes de enviar otra reserva; puede haberse registrado.';
  }
  if (error is StateError) {
    return 'No pudimos validar tu sesión o la respuesta. Vuelve a consultar Mis citas.';
  }
  if (error is PostgrestException) {
    if (error.code == 'PGRST202' || error.code == '42883') {
      return 'El servicio de reservas no está disponible temporalmente. Inténtalo más tarde.';
    }
    if (error.code == '42501') {
      return 'Tu cuenta no tiene acceso. Vuelve a iniciar sesion.';
    }
    if (error.code == '22023' || error.code == 'P0001') {
      return error.message;
    }
    if (error.code == '23505' || error.code == '40001' || error.code == '23P01') {
      return 'Ese horario acaba de ocuparse. Elige otro.';
    }
  }
  return 'No pudimos confirmar el resultado. Actualiza Mis citas antes de volver a intentarlo.';
}

String appointmentStatus(String value) => switch (value) {
  'confirmed' => 'Confirmada',
  'pending_quote' => 'Pendiente de cotizacion / aceptacion',
  'pending_payment' => 'Pendiente de pago',
  'completed' => 'Atendida',
  'cancelled' => 'Cancelada',
  'expired' => 'Vencida',
  _ => value,
};

String appointmentMoney(dynamic cents) => cents == null
    ? 'Por cotizar'
    : 'S/ ${((cents as num) / 100).toStringAsFixed(2)}';

String appointmentDate(String value) {
  final d = DateTime.parse(value).toUtc().subtract(const Duration(hours: 5));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

class AppointmentsButton extends StatelessWidget {
  const AppointmentsButton({this.admin = false, super.key});
  final bool admin;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: OutlinedButton.icon(
      icon: const Icon(Icons.event_note_outlined),
      label: Text(admin ? 'Administrar citas' : 'Mis citas'),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AppointmentsScreen(admin: admin),
        ),
      ),
    ),
  );
}

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({
    this.admin = false,
    this.embedded = false,
    super.key,
  });

  final bool embedded;
  final bool admin;
  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  late Future<List<Map<String, dynamic>>> _future;
  bool _history = false;
  bool _busy = false;
  int _page = 0;
  AppointmentFilter _filter = AppointmentFilter.all;
  bool _filterHasMore = false;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final history = _history;
    final pageIndex = _page;
    final filter = _filter;
    final offset = pageIndex * 20;
    await ref.read(apiSessionProvider.future);
    if (!mounted ||
        _uid == null ||
        FirebaseAuth.instance.currentUser?.uid != _uid) {
      throw StateError('La sesion cambio.');
    }
    Future<List<Map<String, dynamic>>> page(int start) async {
      if (FirebaseAuth.instance.currentUser?.uid != _uid) {
        throw StateError('La sesión cambió.');
      }
      final result = await Supabase.instance.client.rpc(
        'ocean_citas_list',
        params: {
          'p_admin': widget.admin,
          'p_history': history,
          'p_offset': start,
        },
      ).timeout(const Duration(seconds: 30));
      if (FirebaseAuth.instance.currentUser?.uid != _uid) {
        throw StateError('La sesión cambió.');
      }
      return (result as List).map((r) => Map<String, dynamic>.from(r as Map)).toList();
    }
    if (!widget.admin || filter == AppointmentFilter.all) return page(offset);
    // La RPC vigente pagina de 20 en 20. En revisión, filtrar hasta
    // 200 registros por bloque, conservando la posibilidad de avanzar.
    // No se afirma que este bloque represente todo el historial.
    final collected = <Map<String, dynamic>>[];
    bool more = false;
    for (var i = 0; i < 10; i++) {
      final rows = await page(pageIndex * 200 + i * 20);
      collected.addAll(rows.take(20).where((row) => filter.matches(row)));
      more = rows.length > 20;
      if (!more) break;
      if (!mounted || filter != _filter || history != _history || pageIndex != _page) break;
    }
    if (mounted && filter == _filter && history == _history && pageIndex == _page) {
      _filterHasMore = more;
    }
    return collected;
  }

  void _reload() {
    setState(() => _future = _fetch());
  }

  Future<void> _action(Map<String, dynamic> row, String action) async {
    if (_busy) {
      return;
    }
    int? amount = (row['quoted_cents'] as num?)?.toInt();
    if (action == 'quote') {
      amount = await showDialog<int>(
        context: context,
        builder: (_) => _QuoteDialog(initial: amount),
      );
      if (!mounted || amount == null) {
        return;
      }
    }
    if (!mounted) {
      return;
    }
    final description = switch (action) {
      'cancel' => 'Se cancelara la cita y se liberara el horario.',
      'quote' =>
        'Enviar cotizacion de ${appointmentMoney(amount)}. El cliente debera aceptarla.',
      'expire' => 'Cerrar esta solicitud pendiente cuyo horario ya termino.',
      'accept' =>
        'Aceptar ${appointmentMoney(amount)} y confirmar la cita. No se realizara ningun cobro.',
      _ => 'Marcar la cita como atendida. Esto no registra un pago.',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmar accion'),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted ||
          FirebaseAuth.instance.currentUser?.uid != _uid ||
          _uid == null) {
        throw StateError('La sesion cambio.');
      }
      await Supabase.instance.client
          .rpc(
            'ocean_cita_action',
            params: {'p_id': row['id'], 'p_action': action, 'p_amount': amount},
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) {
        return;
      }
      ref.invalidate(serviceAvailabilityProvider);
      if (action == 'cancel' && !widget.admin) {
        await AppointmentReminders.cancel(row['id'] as String);
      }
      if (!mounted) return;
      _reload();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Cita actualizada.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(bookingError(error))));
        _reload();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(bookingIdentityProvider);
    if (_uid == null || FirebaseAuth.instance.currentUser?.uid != _uid) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sesion finalizada')),
        body: const Center(
          child: Text('Vuelve al inicio e ingresa nuevamente.'),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: Text(widget.admin ? 'Administrar citas' : 'Mis citas'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_busy) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              children: [
                ChoiceChip(
                  label: const Text('Próximas'),
                  selected: !_history,
                  onSelected: _busy
                      ? null
                      : (_) {
                          _history = false;
                          _page = 0;
                          _reload();
                        },
                ),
                ChoiceChip(
                  label: const Text('Historial'),
                  selected: _history,
                  onSelected: _busy
                      ? null
                      : (_) {
                          _history = true;
                          _page = 0;
                          _reload();
                        },
                ),
              ],
            ),
          ),
          if (widget.admin)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8, runSpacing: 6,
                children: [
                  for (final filter in AppointmentFilter.values)
                    ChoiceChip(
                      label: Text(filter.label),
                      selected: _filter == filter,
                      onSelected: _busy ? null : (_) {
                        setState(() {
                          _filter = filter;
                          _page = 0;
                          _filterHasMore = false;
                          _future = _fetch();
                        });
                      },
                    ),
                ],
              ),
            ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(bookingError(snapshot.error!)),
                          TextButton(
                            onPressed: _reload,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final rows = snapshot.data ?? [];
                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        Text(
                          widget.admin
                              ? 'Citas del spa · Horario de Perú'
                              : 'Tus visitas a Ocean · Horario de Perú',
                        ),
                        if (widget.admin && _filter != AppointmentFilter.all)
                          const Text('Filtrado por bloques de hasta 200 citas. Usa Siguiente si quedan registros.'),
                        const SizedBox(height: 16),
                        if (rows.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text('No hay citas en esta pagina.'),
                          ),
                        for (final row in (widget.admin && _filter != AppointmentFilter.all ? rows : rows.take(20))) _card(row),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton(
                              onPressed: _busy || _page == 0
                                  ? null
                                  : () {
                                      _page--;
                                      _reload();
                                    },
                              child: const Text('Anterior'),
                            ),
                            Text('Pagina ${_page + 1}'),
                            TextButton(
                              onPressed: _busy || (widget.admin && _filter != AppointmentFilter.all ? !_filterHasMore : rows.length <= 20)
                                  ? null
                                  : () {
                                      _page++;
                                      _reload();
                                    },
                              child: const Text('Siguiente'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _recordLocal(Map<String, dynamic> row) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Registrar dinero recibido'),
        content: Text(
          'Confirma solo si ya recibiste ${paymentMoney(row['total_cents'])} por esta cita. Esta accion registra el pago y no realiza un cargo bancario.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Si, ya lo recibi'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid || _uid == null) {
        throw StateError('La sesión cambió.');
      }
      await Supabase.instance.client
          .rpc(
            'ocean_payment_local',
            params: {'p_id': row['id'], 'p_expected': row['total_cents']},
          )
          .timeout(const Duration(seconds: 30));
      if (mounted) {
        _reload();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(bookingError(e))));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _card(Map<String, dynamic> row) {
    final status = row['status'] as String;
    final future = DateTime.parse(row['starts_at'] as String)
        .isAfter(DateTime.now());
    final ended = !DateTime.parse(row['ends_at'] as String)
        .isAfter(DateTime.now());
    final managed = row['managed'] == true;
    final payment = Map<String, dynamic>.from(row['payment'] as Map? ?? {});
    final paymentLocked = payment['locked'] == true;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              row['service_name'] as String,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: status == 'confirmed' || status == 'completed'
                      ? const Color(0xFFEAF3ED)
                      : const Color(0xFFF2EAF0),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  appointmentStatus(status),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            if (widget.admin) Text('Cliente: ${row['client_name']}'),
            Text('Especialista: ${row['specialist_name']}'),
            Text('Inicio: ${appointmentDate(row['starts_at'] as String)}'),
            Text('Fin: ${appointmentDate(row['ends_at'] as String)}'),
            Text('${row['location_name']} — ${row['address']}'),
            const SizedBox(height: 8),
            Text(
              '${status == 'pending_quote' ? 'Cotizacion' : 'Importe de la cita'}: ${appointmentMoney(row['total_cents'])}',
            ),
            if (managed) Text(paymentLabel(payment)),
            if (managed && oceanGroupReceipts)
              TextButton.icon(
                onPressed: _busy ? null : () async {
                  await Navigator.of(context).push<void>(MaterialPageRoute(
                    builder: (_) => GroupReceiptScreen(
                      appointmentId: row['id'] as String, admin: widget.admin),
                  ));
                  if (mounted) _reload();
                },
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Consultar visita agrupada'),
              ),
            if (!widget.admin && status == 'confirmed' && future) ...[
              if (DateTime.parse(row['starts_at'] as String).difference(DateTime.now()) <= const Duration(hours: 1))
                const Text('Tu cita se acerca. Revisa el horario y llega con anticipación.'),
              AppointmentReminderButton(
                appointmentId: row['id'] as String,
                startsAt: DateTime.parse(row['starts_at'] as String),
                uid: _uid!,
              ),
            ],
            if (managed && !widget.admin && status == 'confirmed' && future)
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => PaymentScreen(
                              appointmentId: row['id'] as String,
                            ),
                          ),
                        );
                        if (mounted) {
                          _reload();
                        }
                      },
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Ver opciones de pago'),
              ),
            if (managed &&
                widget.admin &&
                !paymentLocked &&
                payment['paid'] != true &&
                row['total_cents'] != null &&
                (status == 'confirmed' || status == 'completed'))
              OutlinedButton(
                onPressed: _busy ? null : () => _recordLocal(row),
                child: const Text('Registrar pago recibido en el local'),
              ),

            ExpansionTile(
              title: const Text('Ver ubicación'),
              tilePadding: EdgeInsets.zero,
              children: [
                LocationCard(locationId: row['location_id'] as String),
              ],
            ),
            if (managed &&
                !paymentLocked &&
                future &&
                (status == 'confirmed' || status == 'pending_quote'))
              TextButton(
                onPressed: _busy ? null : () => _action(row, 'cancel'),
                child: const Text('Cancelar cita'),
              ),
            if (managed && future && status == 'pending_quote' && widget.admin)
              FilledButton(
                onPressed: _busy ? null : () => _action(row, 'quote'),
                child: const Text('Enviar cotización'),
              ),
            if (managed &&
                future &&
                status == 'pending_quote' &&
                !widget.admin &&
                row['quoted_cents'] != null)
              FilledButton(
                onPressed: _busy ? null : () => _action(row, 'accept'),
                child: const Text('Aceptar cotización'),
              ),
            if (managed && ended && status == 'pending_quote' && widget.admin)
              TextButton(
                onPressed: _busy ? null : () => _action(row, 'expire'),
                child: const Text('Cerrar solicitud vencida'),
              ),
            if (managed && ended && status == 'confirmed' && widget.admin)
              FilledButton(
                onPressed: _busy ? null : () => _action(row, 'complete'),
                child: const Text('Marcar atendida'),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuoteDialog extends StatefulWidget {
  const _QuoteDialog({this.initial});
  final int? initial;
  @override
  State<_QuoteDialog> createState() => _QuoteDialogState();
}

class _QuoteDialogState extends State<_QuoteDialog> {
  late final _controller = TextEditingController(
    text: widget.initial == null
        ? ''
        : (widget.initial! / 100).toStringAsFixed(2),
  );
  String? _error;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) {
      setState(() => _error = 'Escribe un importe con hasta dos decimales.');
      return;
    }
    final parts = text.split('.');
    final cents =
        int.parse(parts[0]) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
    if (cents <= 0) {
      setState(() => _error = 'El importe debe ser mayor a cero.');
      return;
    }
    Navigator.pop(context, cents);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cotizacion en soles'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(prefixText: 'S/ ', errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Volver'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Continuar')),
    ],
  );
}

