enum AppointmentFilter {
  all('Todas'),
  confirmed('Reservadas sin pago'),
  pendingQuote('Cotización pendiente'),
  localPaid('Pagadas en local'),
  onlinePaid('Pagadas online'),
  pendingPayment('Pago pendiente'),
  review('Pago en revisión'),
  cancelled('Canceladas'),
  completed('Atendidas'),
  expired('Vencidas');

  const AppointmentFilter(this.label);
  final String label;

  bool matches(Map<String, dynamic> row) {
    final status = row['status'];
    final payment = row['payment'] as Map? ?? const {};
    final paid = payment['paid'] == true;
    final needsReview = payment['disputed'] == true ||
        ['processing', 'unknown', 'challenge'].contains(payment['attemptState']);
    return switch (this) {
      all => true,
      confirmed => status == 'confirmed' && !paid && !needsReview,
      pendingQuote => status == 'pending_quote',
      localPaid => paid && !needsReview && payment['provider'] == 'local',
      onlinePaid => paid && !needsReview && payment['provider'] != null && payment['provider'] != 'local',
      pendingPayment => ['confirmed', 'pending_payment', 'completed'].contains(status) && !paid && !needsReview,
      AppointmentFilter.review => needsReview,
      cancelled => status == 'cancelled',
      completed => status == 'completed',
      expired => status == 'expired',
    };
  }
}
