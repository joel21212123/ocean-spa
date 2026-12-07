import '../../payments/payment_screen.dart';

import 'dart:math';
import '../../reminders/appointment_reminders.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../../catalog/data/catalog_service.dart';
import '../../catalog/presentation/widgets/service_availability.dart';
import 'appointments_screen.dart';
import '../../profile/data/customer_profile.dart';
import '../../profile/presentation/profile_screen.dart';

class BookingConfirmation extends ConsumerStatefulWidget {
  const BookingConfirmation({
    this.payOnline = false,
    this.canReserve = true,
    required this.item,
    required this.slot,
    required this.onRecorded,
    required this.onBusy,
    super.key,
  });
  final bool payOnline;
  final bool canReserve;
  final CatalogItem item;
  final ServiceSlot slot;
  final VoidCallback onRecorded;
  final ValueChanged<bool> onBusy;
  @override
  ConsumerState<BookingConfirmation> createState() =>
      _BookingConfirmationState();
}

class _BookingConfirmationState extends ConsumerState<BookingConfirmation> {
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  late final String _request = _uuid();
  bool _busy = false;
  bool _submitted = false;
  String? _error;
  String? _result;
  Map<String, dynamic>? _payment;

  String _uuid() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 15) | 64;
    bytes[8] = (bytes[8] & 63) | 128;
    final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> _reserve() async {
    if (_busy || _result != null || (!widget.canReserve && !_submitted)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    widget.onBusy(true);
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted ||
          _uid == null ||
          FirebaseAuth.instance.currentUser?.uid != _uid) {
        throw StateError('La sesion cambio.');
      }
      final profile = await CustomerProfiles.load(_uid);
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) {
        return;
      }
      if (profile == null) {
        setState(() => _busy = false);
        widget.onBusy(false);
        final saved = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => const ProfileScreen(forBooking: true),
          ),
        );
        if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) {
          return;
        }
        if (saved == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Perfil guardado. Ya puedes confirmar tu reserva.'),
            ),
          );
        }
        return;
      }
      _submitted = true;
      final id = await Supabase.instance.client
          .rpc(
            'ocean_reserve',
            params: {
              'p_request': _request,
              'p_service': widget.item.id,
              'p_specialist': widget.slot.specialistId,
              'p_start': widget.slot.timeKey,
              'p_location': widget.slot.locationId,
              'p_minutes': widget.item.minutes,
              'p_price': widget.item.priceCents,
              'p_quote': widget.item.isQuote,
            },
          )
          .timeout(const Duration(seconds: 30));
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) {
        return;
      }
      if (id is! String || id.isEmpty) {
        throw const FormatException('Respuesta de reserva no reconocida');
      }
      setState(() => _result = id);
      try {
        final payment = await Supabase.instance.client
            .rpc('ocean_payment_status', params: {'p_id': id})
            .timeout(const Duration(seconds: 15));
        if (mounted && FirebaseAuth.instance.currentUser?.uid == _uid) {
          setState(() => _payment = Map<String, dynamic>.from(payment as Map));
        }
      } catch (_) {
        /* La reserva ya existe: consultar el pago desde Mis citas. */
      }
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) {
        return;
      }
      widget.onRecorded();
      ref.invalidate(serviceAvailabilityProvider);
      if (widget.payOnline && !widget.item.isQuote && mounted) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => PaymentScreen(appointmentId: id),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ProfileException
              ? profileError(error)
              : bookingError(error),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        widget.onBusy(false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(bookingIdentityProvider);
    final valid =
        _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;
    return PopScope(
      canPop: !_busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!valid) const Text('La sesion cambio. Regresa al inicio.'),
          if (_result != null && valid) ...[
            const Icon(
              Icons.check_circle_outline,
              size: 48,
              color: Color(0xFF76546F),
            ),
            const Text(
              'Reserva registrada',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              widget.item.isQuote
                  ? 'El horario queda retenido mientras el spa prepara la cotizacion. Podras aceptarla o cancelar desde Mis citas.'
                  : 'Consulta los detalles y el estado actualizado en Mis citas.',
            ),
            Text(
              _payment == null
                  ? 'Consulta el estado del pago en Mis citas.'
                  : paymentLabel(_payment!),
            ),
            if (!widget.item.isQuote)
              TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => PaymentScreen(appointmentId: _result!),
                  ),
                ),
                child: const Text('Ver pago de esta reserva'),
              ),
            if (!widget.item.isQuote)
              AppointmentReminderButton(
                appointmentId: _result!,
                startsAt: widget.slot.startsAt,
                uid: _uid!,
              ),
            SelectableText('Codigo: $_result'),
            const SizedBox(height: 16),
            const AppointmentsButton(),
          ] else if (valid) ...[
            Text(
              widget.item.isQuote
                  ? 'Solicitar retiene este horario. El spa enviara una cotizacion que deberas aceptar. Puedes cancelar antes del inicio.'
                  : 'Al confirmar se reservara este horario. Puedes cancelar antes del inicio. No se realizara ningun cobro.',
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_error!),
                ),
              ),
            FilledButton.icon(
              onPressed: _busy || (!widget.canReserve && !_submitted) ? null : _reserve,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.event_available),
              label: Text(
                _busy
                    ? 'Guardando reserva...'
                    : widget.item.isQuote
                    ? 'Solicitar cita y cotización'
                    : widget.payOnline
                    ? 'Reservar y revisar pago'
                    : 'Reservar y pagar en el local',
              ),
            ),
            if (_error != null) ...[
              if (_submitted) const Text('Si reintentas en esta pantalla, se reutiliza la misma solicitud. Verifica Mis citas antes de empezar otra.'),
              const AppointmentsButton(),
            ],
          ],
        ],
      ),
    );
  }
}
