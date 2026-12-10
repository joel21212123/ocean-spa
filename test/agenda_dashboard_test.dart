import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/admin/operators/agenda_dashboard.dart';
import 'package:ocean_spa/features/admin/operators/agenda_dashboard_model.dart';

AgendaItem sample(String id, String status, String start, {
  String client = 'María Núñez', String specialist = 'Ana',
  String payment = '', String provider = '', String service = 'Manicura',
}) => AgendaItem.operator({
  'id': id, 'status': status, 'service': service,
  'client': client, 'specialist': specialist,
  'starts_at': start, 'ends_at': '2026-12-10T18:00:00Z',
  'total': 3500, 'payment_status': payment, 'payment_provider': provider,
});

void main() {
  final rows = [
    sample('b', 'cancelled', '2026-12-10T17:00:00Z', specialist: 'Rosa', service: 'Pedicure'),
    sample('a', 'confirmed', '2026-12-10T15:00:00Z', payment: 'captured', provider: 'culqi'),
    sample('c', 'pending_quote', '2026-12-10T16:00:00Z', payment: 'authorized'),
    sample('d', 'completed', '2026-12-10T14:00:00Z', payment: 'captured', provider: 'local'),
  ];

  test('summary counts, stable sorting and accent-insensitive search', () {
    final m = AgendaMetrics(rows);
    expect([m.total,m.confirmed,m.pending,m.completed,m.cancelled], [4,1,1,1,1]);
    expect(filterAgenda(rows, showFinancial: true).map((r) => r.id), ['d','a','c','b']);
    expect(filterAgenda(rows, showFinancial: true, search: 'maria nunez').length, 4);
    expect(filterAgenda(rows, showFinancial: true, specialist: 'Rosa').single.id, 'b');
    expect(filterAgenda(rows, showFinancial: true, status: AgendaStatusFilter.pending).single.id, 'c');
  });

  test('payment filters do not equate authorization with confirmed money', () {
    expect(filterAgenda(rows, showFinancial: true, payment: AgendaPaymentFilter.online).single.id, 'a');
    expect(filterAgenda(rows, showFinancial: true, payment: AgendaPaymentFilter.local).single.id, 'd');
    expect(filterAgenda(rows, showFinancial: true, payment: AgendaPaymentFilter.authorized).single.id, 'c');
    final unknown = sample('x', 'confirmed', '2026-12-10T15:00:00Z', payment: 'captured');
    expect(unknown.paymentCategory, AgendaPaymentFilter.review);
    expect(unknown.paymentLabel, contains('origen por revisar'));
  });

  test('specialist cannot search by client or filter private payment details', () {
    expect(filterAgenda(rows, showFinancial: false, search: 'maria').isEmpty, true);
    expect(filterAgenda(rows, showFinancial: false, payment: AgendaPaymentFilter.online).length, 4);
  });

  test('admin payment preview respects verified real payment, dispute and test', () {
    AgendaItem entry(Map<String, dynamic> payment) => AgendaItem.admin({
      'id':'1','service_name':'Spa','status':'confirmed','payment':payment,
    });
    expect(entry({'paid':true,'provider':'culqi','paymentStatus':'captured'}).paymentCategory, AgendaPaymentFilter.online);
    expect(entry({'paid':false,'provider':'culqi','mode':'test','attemptState':'paid'}).paymentLabel, contains('Prueba'));
    expect(entry({'paid':true,'provider':'culqi','disputed':true}).paymentCategory, AgendaPaymentFilter.review);
    expect(entry({'paid':false,'paymentStatus':'captured'}).paymentCategory, AgendaPaymentFilter.review);
    expect(entry({'paymentStatus':'partially_refunded'}).paymentCategory, AgendaPaymentFilter.review);
  });

  test('operator nested payment distinguishes disputes and test captures', () {
    final row = AgendaItem.operator({
      'id':'a','service':'Manicura','status':'confirmed','location':'Sede Piura',
      'payment_status':'captured','payment_provider':'culqi',
      'payment':{'paid':true,'paymentStatus':'captured','provider':'culqi','disputed':true},
    });
    expect(row.paymentCategory, AgendaPaymentFilter.review);
    expect(row.paymentLabel, contains('verificación'));
    expect(filterAgenda([row],showFinancial:true,search:'piura').single.id,'a');
  });

  test('Lima date and time cross UTC midnight; only confirmed appointments are upcoming', () {
    final utc = DateTime.utc(2026,12,11,3,15);
    expect(agendaDateLabel(limaDate(utc)), '10/12/2026');
    expect(limaTime(utc), '22:15');
    expect(rows[1].isUpcoming(DateTime.utc(2026,12,10,14)), true);
    expect(rows[0].isUpcoming(DateTime.utc(2026,12,10,14)), false);
  });

  for (final width in [320.0, 1200.0]) {
    testWidgets('responsive dashboard at width $width, search and expand details', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 840);
      addTearDown(() => tester.view.resetPhysicalSize());
      addTearDown(() => tester.view.resetDevicePixelRatio());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: AgendaDashboard(items: rows, showFinancial: true,
          scope: 'Resumen del día', now: DateTime.utc(2026,12,10,14)),
      ))));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final search = find.byType(TextField);
      await tester.ensureVisible(search);
      await tester.enterText(search, 'Pedicure');
      await tester.pumpAndSettle();
      expect(find.text('1 de 4 reservas'), findsOneWidget);
      final card = find.byKey(const ValueKey('agenda-reservation-b'));
      expect(card, findsOneWidget);
      await tester.ensureVisible(card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Detalle de reserva'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('payment quick filter shows matching reservation and can be cleared', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: AgendaDashboard(items: rows, showFinancial: true, scope: 'Mi agenda'),
    ))));
    await tester.pumpAndSettle();
    final chip = find.byKey(const ValueKey('payment-quick-online'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('1 de 4 reservas'), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-reservation-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('agenda-reservation-d')), findsNothing);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('4 de 4 reservas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('specialist UI does not render client or payment data', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(
      child: AgendaDashboard(items: rows, showFinancial: false, scope: 'Mi agenda'),
    ))));
    await tester.pumpAndSettle();
    expect(find.text('María Núñez'), findsNothing);
    expect(find.text('Pagado online'), findsNothing);
    expect(find.text('Estado de pago'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
