import '../../../payments/payment_screen.dart';

// Revisa la seleccion y confirma una reserva sin realizar cobros.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog_service.dart';
import '../../../appointments/presentation/booking_confirmation.dart';
import 'location_card.dart';
import 'service_availability.dart';

class BookingSummaryScreen extends ConsumerStatefulWidget {
  const BookingSummaryScreen({
    required this.item,
    required this.slot,
    this.onBooked,
    super.key,
  });
  final CatalogItem item;
  final ServiceSlot slot;
  final VoidCallback? onBooked;

  @override
  ConsumerState<BookingSummaryScreen> createState() =>
      _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends ConsumerState<BookingSummaryScreen> {
  bool? _online;
  bool _recorded = false;
  bool _saving = false;
  CatalogItem get item => widget.item;
  ServiceSlot get slot => widget.slot;
  @override
  Widget build(BuildContext context) {
    final day = slot.startsAt.toUtc().subtract(const Duration(hours: 5));
    final date =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final provider = serviceAvailabilityProvider((
      serviceId: item.id,
      date: date,
      userId: uid ?? '',
    ));
    final availability = uid == null ? null : ref.watch(provider);
    final stillAvailable =
        availability?.asData?.value.any(
          (candidate) =>
              candidate.specialistId == slot.specialistId &&
              candidate.timeKey == slot.timeKey,
        ) ??
        false;

    final horizontalInset = ((MediaQuery.sizeOf(context).width - 780) / 2)
        .clamp(20.0, double.infinity).toDouble();
    return Scaffold(
      backgroundColor: const Color(0xFFFFFCFA),
      appBar: AppBar(
        title: Text(
          _online == null && !item.isQuote
              ? 'Método de pago'
              : 'Revisa tu reserva',
        ),
      ),
      body: SafeArea(
        child: _online == null && !item.isQuote
            ? SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(horizontalInset, 20, horizontalInset, 32),
                child: PaymentChoice(
                  onSelected: (value) => setState(() => _online = value),
                ),
              )
            : ListView(
                padding: EdgeInsets.fromLTRB(horizontalInset, 20, horizontalInset, 32),
                children: [
                  const Text('REVISIÓN FINAL', style: TextStyle(
                    color: Color(0xFF76546F), fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Text(
                    item.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(item.category),
                  const SizedBox(height: 8),
                  const Text('Comprueba los datos de tu cita antes de confirmarla.',
                    style: TextStyle(color: Color(0xFF776D78), height: 1.5)),
                  if (item.description.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(item.description),
                    ),
                  if (!item.isQuote)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _online == true
                            ? 'Pago online: revisarás el total final antes del cobro.'
                            : 'Pagas hoy S/ 0.00. El importe se paga en el local.',
                      ),
                    ),
                  const SizedBox(height: 24),
                  _SummaryLine(
                    icon: Icons.person_outline,
                    title: 'Especialista',
                    value: slot.specialistName,
                  ),
                  _SummaryLine(
                    icon: Icons.calendar_month_outlined,
                    title: 'Fecha',
                    value:
                        '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}/${day.year}',
                  ),
                  _SummaryLine(
                    icon: Icons.schedule,
                    title: 'Horario en Perú',
                    value: '${slot.startLabel} – ${slot.endLabel}',
                  ),
                  _SummaryLine(
                    icon: Icons.timelapse,
                    title: 'Duración del servicio',
                    value: item.durationLabel,
                  ),
                  const SizedBox(height: 16),
                  Card(
                    elevation: 0,
                    color: const Color(0xFFF2EAF0),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            item.isQuote
                                ? 'Precio inicial de referencia'
                                : 'Precio publicado',
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.priceLabel,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          if (item.isQuote) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'El spa debe confirmar la cotización antes del pago. Este importe no es un total final.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  LocationCard(locationId: slot.locationId),
                  const SizedBox(height: 20),
                  if (!_recorded)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        uid == null
                            ? 'Inicia sesión para comprobar la disponibilidad.'
                            : availability!.isLoading
                            ? 'Comprobando el horario seleccionado…'
                            : availability.hasError
                            ? 'No pudimos comprobar el horario. Inténtalo otra vez.'
                            : stillAvailable
                            ? 'El horario está disponible en la última consulta. Todavía no has reservado ni realizado un pago.'
                            : 'Este horario ya no está disponible. Vuelve y elige otro.',
                        style: const TextStyle(height: 1.5),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (!_recorded)
                    TextButton.icon(
                      onPressed:
                          _saving || uid == null || availability!.isLoading
                          ? null
                          : () => ref.invalidate(provider),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Actualizar disponibilidad'),
                    ),
                  const SizedBox(height: 12),
                  BookingConfirmation(
                    payOnline: _online == true,
                    item: item,
                    slot: slot,
                    canReserve: stillAvailable,
                    onRecorded: () {
                      setState(() => _recorded = true);
                      widget.onBooked?.call();
                    },
                    onBusy: (value) => setState(() => _saving = value),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Volver a mi selección'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({
    required this.icon,
    required this.title,
    required this.value,
  });
  final IconData icon;
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: const Color(0xFF76546F)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 12, color: Color(0xFF776D78)),
              ),
              const SizedBox(height: 4),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
}
