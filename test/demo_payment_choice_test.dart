import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/payments/payment_screen.dart';

void main() {
  testWidgets('la demo permite solo la elección de pago en el local', (tester) async {
    expect(oceanDemo, isTrue, reason: 'Ejecutar con --dart-define=OCEAN_DEMO=true');
    bool? selected;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: PaymentChoice(onSelected: (value) => selected = value),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Pagar ahora'), findsNothing);
    expect(find.text('En el local'), findsOneWidget);
    final action = find.text('Revisar mi reserva');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(selected, isFalse);
  }, skip: !oceanDemo);
}
