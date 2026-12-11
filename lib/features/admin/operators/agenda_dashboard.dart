import 'package:flutter/material.dart';
import 'agenda_dashboard_model.dart';

const _plum = Color(0xFF52324F);
const _muted = Color(0xFF746874);
const _surface = Color(0xFFF8F3F6);
const _green = Color(0xFF246B4A);
const _amber = Color(0xFF9A5C12);
const _red = Color(0xFFA43B48);

const _statusLabels = {
  AgendaStatusFilter.all: 'Todas',
  AgendaStatusFilter.confirmed: 'Confirmadas',
  AgendaStatusFilter.pending: 'Pendientes',
  AgendaStatusFilter.completed: 'Atendidas',
  AgendaStatusFilter.cancelled: 'Canceladas',
  AgendaStatusFilter.expired: 'Vencidas',
};
const _paymentLabels = {
  AgendaPaymentFilter.all: 'Todos los pagos',
  AgendaPaymentFilter.online: 'Pagado online',
  AgendaPaymentFilter.local: 'Pagado en local',
  AgendaPaymentFilter.authorized: 'Autorizado',
  AgendaPaymentFilter.unconfirmed: 'Sin pago confirmado',
  AgendaPaymentFilter.review: 'Por revisar / reembolsos',
};

Color _statusColor(AgendaItem row) {
  if (row.status == 'confirmed' || row.status == 'completed') return _green;
  if (row.pending) return _amber;
  if (row.status == 'cancelled' || row.status == 'expired') return _red;
  return _muted;
}

// Read-only summary. The parent owns authenticated RPC loads and authorization.
class AgendaDashboard extends StatefulWidget {
  const AgendaDashboard({
    super.key,
    required this.items,
    required this.scope,
    required this.showFinancial,
    this.showDates = false,
    this.now,
  });

  final List<AgendaItem> items;
  final String scope;
  final bool showFinancial;
  final bool showDates;
  final DateTime? now;

  @override
  State<AgendaDashboard> createState() => _AgendaDashboardState();
}

class _AgendaDashboardState extends State<AgendaDashboard> {
  final _search = TextEditingController();
  AgendaStatusFilter _status = AgendaStatusFilter.all;
  AgendaPaymentFilter _payment = AgendaPaymentFilter.all;
  String? _specialist, _selectedId;
  int _limit = 20;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() => setState(() {
    _search.clear();
    _status = AgendaStatusFilter.all;
    _payment = AgendaPaymentFilter.all;
    _specialist = null;
    _selectedId = null;
    _limit = 20;
  });

  void _selectStatus(AgendaStatusFilter filter) => setState(() {
    _status = filter;
    _selectedId = null;
    _limit = 20;
  });

  Widget _metric(String label, int count, IconData icon, Color color,
      AgendaStatusFilter filter, double width) {
    final selected = _status == filter;
    return SizedBox(
      width: width,
      child: Material(
        color: selected ? const Color(0xFFF0E4EF) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? _plum : const Color(0xFFE7DEE5)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _selectStatus(filter),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(height: 8),
                Text('$count', style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 28)),
                Text(label, style: const TextStyle(color: _muted, height: 1.25)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = filterAgenda(widget.items, showFinancial: widget.showFinancial);
    final metrics = AgendaMetrics(all);
    final paymentCounts = <AgendaPaymentFilter, int>{
      for (final value in AgendaPaymentFilter.values.where((v) => v != AgendaPaymentFilter.all))
        value: all.where((r) => r.paymentCategory == value).length,
    };
    final specialistNames = all.map((r) => r.specialist).where((s) => s.isNotEmpty).toSet().toList()..sort();
    final selectedSpecialist = specialistNames.contains(_specialist) ? _specialist : null;
    final filtered = filterAgenda(all, status: _status, payment: _payment,
      specialist: selectedSpecialist, search: _search.text, showFinancial: widget.showFinancial);
    final now = widget.now ?? DateTime.now();
    final upcomingRows = all.where((r) => r.isUpcoming(now));
    final upcoming = upcomingRows.isEmpty ? null : upcomingRows.first;
    final inProgress = all.where((r) => r.isInProgress(now)).length;
    AgendaItem? selected;
    for (final row in filtered.take(_limit)) {
      if (row.id == _selectedId) {
        selected = row;
        break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.scope, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _muted)),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (_, c) {
          final columns = c.maxWidth >= 860 ? 5 : c.maxWidth >= 560 ? 3 : 2;
          final width = (c.maxWidth - (columns - 1) * 10) / columns;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            _metric('Citas', metrics.total, Icons.calendar_month_outlined, _plum, AgendaStatusFilter.all, width),
            _metric('Confirmadas', metrics.confirmed, Icons.event_available_outlined, _green, AgendaStatusFilter.confirmed, width),
            _metric('Pendientes', metrics.pending, Icons.schedule, _amber, AgendaStatusFilter.pending, width),
            _metric('Atendidas', metrics.completed, Icons.task_alt, _green, AgendaStatusFilter.completed, width),
            _metric('Canceladas', metrics.cancelled, Icons.event_busy_outlined, _red, AgendaStatusFilter.cancelled, width),
          ]);
        }),
        const SizedBox(height: 14),
        DecoratedBox(decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.schedule_rounded, color: _plum),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Próxima cita confirmada', style: TextStyle(fontWeight: FontWeight.w700, color: _plum)),
                const SizedBox(height: 4),
                Text(upcoming == null ? 'No hay otra cita confirmada en esta vista.'
                  : '${widget.showDates ? '${agendaDateLabel(limaDate(upcoming.startsAt!))} · ' : ''}${limaTime(upcoming.startsAt)} · ${upcoming.service} · ${upcoming.specialist}'),
                if (inProgress > 0) Text('$inProgress cita(s) en el intervalo de atención. No implica asistencia verificada.', style: const TextStyle(color: _muted)),
              ])),
            ]),
          ),
        ),
        if (widget.showFinancial) ...[
          const SizedBox(height: 14),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(padding: const EdgeInsets.all(14), child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Pagos · selección rápida', style: TextStyle(fontWeight: FontWeight.w700, color: _plum)),
                const SizedBox(height: 4),
                const Text('Cantidad de reservas, no monto recaudado.', style: TextStyle(color: _muted)),
                const SizedBox(height: 8),
                if (all.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(height: 11, child: Row(children: [
                      for (final e in paymentCounts.entries.where((v) => v.value > 0))
                        Expanded(flex: e.value, child: ColoredBox(color: switch(e.key) {
                          AgendaPaymentFilter.online => _green,
                          AgendaPaymentFilter.local => _plum,
                          AgendaPaymentFilter.authorized => _amber,
                          AgendaPaymentFilter.review => _red,
                          _ => const Color(0xFFB7ADB6),
                        })),
                    ])),
                  ),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  for (final e in paymentCounts.entries)
                    ChoiceChip(
                      key: ValueKey('payment-quick-${e.key.name}'),
                      label: Text('${_paymentLabels[e.key]} · ${e.value}'),
                      selected: _payment == e.key,
                      onSelected: (selected) => setState(() {
                        _payment = selected ? e.key : AgendaPaymentFilter.all;
                        _selectedId = null;
                        _limit = 20;
                      }),
                    ),
                ]),
              ],
            )),
          ),
        ],
        if (widget.showFinancial && specialistNames.length > 1) ...[
          const SizedBox(height: 8),
          Card(margin: EdgeInsets.zero, child: ExpansionTile(
            title: const Text('Carga del equipo', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Citas registradas por especialista, no disponibilidad real'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              SizedBox(width: double.infinity, child: Wrap(spacing: 8, runSpacing: 4, children: [
                for (final s in specialistNames)
                  ChoiceChip(
                    label: Text('$s · ${all.where((r) => r.specialist == s).length}'),
                    selected: selectedSpecialist == s,
                    onSelected: (selected) => setState(() {
                      _specialist = selected ? s : null;
                      _limit = 20;
                      _selectedId = null;
                    }),
                  ),
              ])),
            ],
          )),
        ],
        const SizedBox(height: 20),
        Text('Explorar reservas', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        TextField(
          controller: _search,
          decoration: InputDecoration(
            labelText: widget.showFinancial ? 'Buscar cliente, servicio, sede o especialista' : 'Buscar servicio, sede o especialista',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty ? null : IconButton(
              tooltip: 'Borrar búsqueda', onPressed: () => setState(() { _search.clear(); _limit = 20; }), icon: const Icon(Icons.close)),
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() { _limit = 20; _selectedId = null; }),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 6, children: [
          for (final entry in _statusLabels.entries)
            ChoiceChip(label: Text(entry.value), selected: _status == entry.key,
              onSelected: (_) => _selectStatus(entry.key)),
        ]),
        const SizedBox(height: 12),
        LayoutBuilder(builder: (_, c) {
          final controls = <Widget>[
            if (widget.showFinancial)
              DropdownButtonFormField<AgendaPaymentFilter>(
                key: ValueKey(_payment),
                initialValue: _payment,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Estado de pago', border: OutlineInputBorder()),
                items: [for (final p in _paymentLabels.entries)
                  DropdownMenuItem(value: p.key, child: Text(p.value, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() { _payment = v ?? AgendaPaymentFilter.all; _selectedId = null; _limit = 20; }),
              ),
            if (specialistNames.length > 1)
              DropdownButtonFormField<String>(
                key: ValueKey(selectedSpecialist ?? ''),
                initialValue: selectedSpecialist ?? '',
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Especialista', border: OutlineInputBorder()),
                items: [const DropdownMenuItem(value: '', child: Text('Todos los especialistas')),
                  for (final s in specialistNames) DropdownMenuItem(value: s, child: Text(s, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() { _specialist = v == '' ? null : v; _selectedId = null; _limit = 20; }),
              ),
          ];
          return Wrap(spacing: 12, runSpacing: 12, children: [
            for (final control in controls)
              SizedBox(width: c.maxWidth >= 700 ? (c.maxWidth - 12) / 2 : c.maxWidth, child: control),
          ]);
        }),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text('${filtered.length} de ${all.length} reservas', style: const TextStyle(color: _muted))),
          TextButton.icon(onPressed: _clear, icon: const Icon(Icons.filter_alt_off_outlined), label: const Text('Limpiar')),
        ]),
        if (filtered.isEmpty)
          const Padding(padding: EdgeInsets.symmetric(vertical: 28), child: Center(
            child: Column(children: [Icon(Icons.event_busy_outlined, color: _muted, size: 32), SizedBox(height: 8),
              Text('No hay reservas que coincidan.', textAlign: TextAlign.center)]),
          ))
        else LayoutBuilder(builder: (_, c) {
          final wide = c.maxWidth >= 920;
          final content = Column(
            children: [
              for (final row in filtered.take(_limit)) ...[
                _reservation(row, selected?.id == row.id),
                if (!wide && selected?.id == row.id) _details(row),
              ],
              if (filtered.length > _limit)
                TextButton.icon(onPressed: () => setState(() => _limit += 20), icon: const Icon(Icons.expand_more), label: const Text('Ver más reservas')),
            ],
          );
          if (!wide) return content;
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: content),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: selected == null
                ? const Card(child: Padding(padding: EdgeInsets.all(24),
                  child: Column(children: [Icon(Icons.touch_app_outlined, color: _plum, size: 32), SizedBox(height: 12),
                    Text('Selecciona una reserva para ver todos sus detalles.', textAlign: TextAlign.center)])))
                : _details(selected)),
          ]);
        }),
      ],
    );
  }

  Widget _reservation(AgendaItem row, bool selected) {
    final color = _statusColor(row);
    return Card(
      key: ValueKey('agenda-reservation-${row.id}'),
      color: selected ? _surface : Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? _plum : const Color(0xFFE7DEE5))),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selectedId = selected ? null : row.id),
        child: Padding(padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 68, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(limaTime(row.startsAt), style: const TextStyle(fontWeight: FontWeight.w700, color: _plum, fontSize: 17)),
              Text('a ${limaTime(row.endsAt)}', style: const TextStyle(color: _muted, fontSize: 12)),
              if (widget.showDates && row.startsAt != null)
                Text(agendaDateLabel(limaDate(row.startsAt!)), style: const TextStyle(color: _muted, fontSize: 11)),
            ])),
            Container(width: 3, height: 56, margin: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(row.service.isEmpty ? 'Servicio' : row.service, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(row.specialist, style: const TextStyle(color: _muted), maxLines: 2, overflow: TextOverflow.ellipsis),
              if (widget.showFinancial && row.client.isNotEmpty) Text(row.client, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 5),
              Wrap(spacing: 10, runSpacing: 4, children: [
                Text(row.statusLabel, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
                if (widget.showFinancial) Text(row.paymentLabel, style: const TextStyle(fontSize: 12, color: _muted)),
              ]),
            ])),
            Icon(selected ? Icons.expand_less : Icons.chevron_right, color: _muted),
          ]),
        ),
      ),
    );
  }

  Widget _details(AgendaItem row) => Card(
    color: _surface,
    margin: const EdgeInsets.only(bottom: 10),
    child: Padding(padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(child: Text('Detalle de reserva', style: TextStyle(fontWeight: FontWeight.w700, color: _plum))),
          IconButton(tooltip: 'Cerrar detalle', onPressed: () => setState(() => _selectedId = null), icon: const Icon(Icons.close)),
        ]),
        Text(row.service, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        if (row.startsAt != null) _detail('Fecha (Perú)', agendaDateLabel(limaDate(row.startsAt!))),
        _detail('Horario', '${limaTime(row.startsAt)} – ${limaTime(row.endsAt)}'),
        _detail('Especialista', row.specialist),
        if (row.location.isNotEmpty) _detail('Sede', row.location),
        _detail('Estado', row.statusLabel),
        if (widget.showFinancial) ...[
          _detail('Cliente', row.client.isEmpty ? 'No disponible' : row.client),
          _detail('Pago', row.paymentLabel),
          _detail('Importe registrado', row.amountLabel),
          const SizedBox(height: 6),
          const Text('El estado del pago corresponde a lo registrado por el servidor. No certifica un cobro nuevo.', style: TextStyle(color: _muted, fontSize: 12)),
        ],
      ]),
    ),
  );

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: _muted, fontSize: 12)),
      Text(value.isEmpty ? 'No disponible' : value),
    ]),
  );
}
