// Data-only model for the daily operational dashboard. Never confers authority.
enum AgendaStatusFilter { all, confirmed, pending, completed, cancelled, expired }
enum AgendaPaymentFilter { all, online, local, authorized, unconfirmed, review }

String _string(dynamic v) => v is String ? v : '';
DateTime? _timestamp(dynamic v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
String _two(int n) => n.toString().padLeft(2, '0');

DateTime limaDate(DateTime time) {
  final d = time.toUtc().subtract(const Duration(hours: 5));
  return DateTime(d.year, d.month, d.day);
}

String limaTime(DateTime? time) {
  if (time == null) return '—';
  final d = time.toUtc().subtract(const Duration(hours: 5));
  return '${_two(d.hour)}:${_two(d.minute)}';
}

String agendaDateLabel(DateTime day) =>
    '${_two(day.day)}/${_two(day.month)}/${day.year}';

String agendaSearchKey(String value) {
  var result = value.toLowerCase().trim();
  const accents = {'á':'a','é':'e','í':'i','ó':'o','ú':'u','ü':'u','ñ':'n'};
  for (final entry in accents.entries) {
    result = result.replaceAll(entry.key, entry.value);
  }
  return result;
}

class AgendaItem {
  AgendaItem({
    required this.id,
    required this.service,
    required this.specialist,
    required this.client,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.paymentStatus,
    required this.paymentProvider,
    required this.totalCents,
    this.paymentNote,
    this.location = '',
  });

  factory AgendaItem.operator(Map<String, dynamic> row) {
    // The new RPC provides the same sanitized payment snapshot as admin.
    // Older deployed RPCs return only flat status/provider; keep compatibility.
    if (row['payment'] is Map) {
      return AgendaItem.admin({
        'id': row['id'], 'service_name': row['service'],
        'specialist_name': row['specialist'], 'client_name': row['client'],
        'location_name': row['location'], 'status': row['status'],
        'starts_at': row['starts_at'], 'ends_at': row['ends_at'],
        'payment': row['payment'], 'total_cents': row['total'],
      });
    }
    return AgendaItem(
      id: _string(row['id']), service: _string(row['service']),
      specialist: _string(row['specialist']), client: _string(row['client']),
      location: _string(row['location']), status: _string(row['status']),
      startsAt: _timestamp(row['starts_at']), endsAt: _timestamp(row['ends_at']),
      paymentStatus: _string(row['payment_status']),
      paymentProvider: _string(row['payment_provider']),
      totalCents: _cents(row['total']),
    );
  }

  factory AgendaItem.admin(Map<String, dynamic> row) {
    final payment = row['payment'] is Map ? row['payment'] as Map : const {};
    final status = _string(payment['paymentStatus']);
    final attempt = _string(payment['attemptState']);
    final test = payment['mode'] == 'test' && (attempt == 'paid' || payment['paid'] == true);
    final review = payment['disputed'] == true ||
        ['processing', 'unknown', 'challenge'].contains(attempt);
    final note = review ? 'Pago en verificación · no repetir el cobro'
        : test ? 'Prueba completada · pago real pendiente' : null;
    return AgendaItem(
      id: _string(row['id']), service: _string(row['service_name']),
      specialist: _string(row['specialist_name']), client: _string(row['client_name']),
      location: _string(row['location_name']),
      status: _string(row['status']), startsAt: _timestamp(row['starts_at']),
      endsAt: _timestamp(row['ends_at']), paymentStatus: review ? 'review' : test ? 'test' :
          ['refunded', 'partially_refunded'].contains(status) ? status :
          payment['paid'] == true ? 'captured' :
          status == 'captured' ? 'review' : status,
      paymentNote: note,
      paymentProvider: _string(payment['provider']), totalCents: _cents(row['total_cents']),
    );
  }

  static int? _cents(dynamic value) {
    if (value is num && value.isFinite && value >= 0 && value == value.round()) {
      return value.toInt();
    }
    return null;
  }

  final String id, service, specialist, client, status, paymentStatus, paymentProvider, location;
  final DateTime? startsAt, endsAt;
  final int? totalCents;
  final String? paymentNote;

  String get statusLabel => switch(status) {
    'confirmed' => 'Confirmada', 'pending_quote' => 'Por cotizar',
    'pending_payment' => 'Pendiente de pago', 'completed' => 'Atendida',
    'cancelled' => 'Cancelada', 'expired' => 'Vencida', _ => 'Estado por revisar',
  };

  AgendaPaymentFilter get paymentCategory {
    if (paymentStatus == 'captured') {
      if (paymentProvider == 'local') return AgendaPaymentFilter.local;
      if (paymentProvider == 'culqi') return AgendaPaymentFilter.online;
      return AgendaPaymentFilter.review;
    }
    if (paymentStatus == 'authorized') return AgendaPaymentFilter.authorized;
    if (['refunded', 'partially_refunded', 'review'].contains(paymentStatus)) {
      return AgendaPaymentFilter.review;
    }
    return AgendaPaymentFilter.unconfirmed;
  }

  String get paymentLabel => paymentNote ?? (switch (paymentCategory) {
    AgendaPaymentFilter.local => 'Pagado en local',
    AgendaPaymentFilter.online => 'Pagado online',
    AgendaPaymentFilter.authorized => 'Autorizado · por confirmar',
    AgendaPaymentFilter.review => paymentStatus == 'captured'
        ? 'Pagado · origen por revisar' : paymentStatus == 'review' ? 'Pago por revisar' : 'Reembolso · por revisar',
    _ => 'Sin pago confirmado',
  });

  String get amountLabel => totalCents == null
      ? 'Importe no confirmado' : 'S/ ${(totalCents! / 100).toStringAsFixed(2)}';

  bool get pending => status == 'pending_quote' || status == 'pending_payment';

  bool matchesStatus(AgendaStatusFilter filter) => switch(filter) {
    AgendaStatusFilter.all => true,
    AgendaStatusFilter.confirmed => status == 'confirmed',
    AgendaStatusFilter.pending => pending,
    AgendaStatusFilter.completed => status == 'completed',
    AgendaStatusFilter.cancelled => status == 'cancelled',
    AgendaStatusFilter.expired => status == 'expired',
  };

  bool isUpcoming(DateTime now) => status == 'confirmed' &&
      startsAt != null && !startsAt!.isBefore(now.toUtc());

  bool isInProgress(DateTime now) => status == 'confirmed' &&
      startsAt != null && endsAt != null && !startsAt!.isAfter(now.toUtc()) &&
      endsAt!.isAfter(now.toUtc());
}

List<AgendaItem> filterAgenda(
  Iterable<AgendaItem> rows, {
  AgendaStatusFilter status = AgendaStatusFilter.all,
  AgendaPaymentFilter payment = AgendaPaymentFilter.all,
  String search = '',
  String? specialist,
  required bool showFinancial,
}) {
  final query = agendaSearchKey(search);
  final filtered = rows.where((row) =>
      row.matchesStatus(status) &&
      (!showFinancial || payment == AgendaPaymentFilter.all || row.paymentCategory == payment) &&
      (specialist == null || row.specialist == specialist) &&
      (query.isEmpty || agendaSearchKey(
        '${row.service} ${row.specialist} ${row.location} ${showFinancial ? row.client : ''}'
      ).contains(query))).toList();
  filtered.sort((a,b) {
    if (a.startsAt == null) return b.startsAt == null ? a.id.compareTo(b.id) : 1;
    if (b.startsAt == null) return -1;
    final order = a.startsAt!.compareTo(b.startsAt!);
    return order == 0 ? a.id.compareTo(b.id) : order;
  });
  return filtered;
}

class AgendaMetrics {
  AgendaMetrics(Iterable<AgendaItem> rows)
    : total = rows.length,
      confirmed = rows.where((r) => r.status == 'confirmed').length,
      pending = rows.where((r) => r.pending).length,
      completed = rows.where((r) => r.status == 'completed').length,
      cancelled = rows.where((r) => r.status == 'cancelled').length,
      expired = rows.where((r) => r.status == 'expired').length;

  final int total, confirmed, pending, completed, cancelled, expired;
}
