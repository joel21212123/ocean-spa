import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/app/theme/ocean_theme.dart';
import 'package:ocean_spa/core/widgets/ocean_web_booking.dart';
import 'package:ocean_spa/features/payments/payment_screen.dart';

void main() {
  for (final viewport in [const Size(320, 680), const Size(390, 844), const Size(1200, 800)]) {
    testWidgets('ambas formas de pago se pueden elegir en ${viewport.width}px', (tester) async {
      await tester.binding.setSurfaceSize(viewport);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int selected = 0;
      int? result;
      await tester.pumpWidget(MaterialApp(
        theme: OceanTheme.lightTheme,
        home: Scaffold(body: Center(child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: StatefulBuilder(builder: (_, setState) => OceanBookingPaymentOptions(
              selectedIndex: selected,
              onSelected: (value) => setState(() => selected = value),
              onContinue: () => result = selected,
            )),
          ),
        ))),
      ));
      await tester.pumpAndSettle();
      expect(find.text('Pagar en el local'), findsOneWidget);
      expect(find.text('Pagar online'), findsOneWidget);
      await tester.ensureVisible(find.text('Pagar online'));
      await tester.tap(find.text('Pagar online'));
      await tester.pumpAndSettle();
      expect(selected, 1);
      await tester.ensureVisible(find.text('Revisar mi reserva'));
      await tester.tap(find.text('Revisar mi reserva'));
      expect(result, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('la variante de demo no presenta ni selecciona el pago online', (tester) async {
    expect(oceanDemo, isTrue);
    bool? result;
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: OceanTheme.lightTheme,
      home: Scaffold(body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: PaymentChoice(onSelected: (value) => result = value),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Pagar en el local'), findsOneWidget);
    expect(find.text('Pagar online'), findsNothing);
    expect(find.textContaining('No se realizan cobros online'), findsOneWidget);
    await tester.ensureVisible(find.text('Revisar mi reserva'));
    await tester.tap(find.text('Revisar mi reserva'));
    expect(result, isFalse);
    expect(tester.takeException(), isNull);
  }, skip: !oceanDemo);

  testWidgets('los pasos de reserva caben en un teléfono compacto', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: OceanTheme.lightTheme,
      home: const Scaffold(body: Padding(
        padding: EdgeInsets.all(20),
        child: Column(children: [
          OceanBookingStepHeading(number: 1, title: 'Elige la fecha'),
          SizedBox(height: 12),
          OceanBookingStepHeading(number: 2, title: 'Elige un especialista'),
          SizedBox(height: 12),
          OceanBookingStepHeading(number: 3, title: 'Elige tu horario'),
        ]),
      )),
    ));
    expect(find.text('Elige la fecha'), findsOneWidget);
    expect(find.text('Elige un especialista'), findsOneWidget);
    expect(find.text('Elige tu horario'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
