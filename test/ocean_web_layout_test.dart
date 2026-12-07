import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/core/layout/ocean_web_layout.dart';

void main() {
  test('la cuadrícula web se ajusta a móviles, tabletas y escritorio', () {
    expect(OceanWebLayout.isDesktop(949), isFalse);
    expect(OceanWebLayout.isDesktop(950), isTrue);
    expect(OceanWebLayout.catalogColumns(280), 1);
    expect(OceanWebLayout.catalogColumns(320), 2);
    expect(OceanWebLayout.catalogColumns(760), 3);
    expect(OceanWebLayout.catalogColumns(1080), 4);
    for (final width in <double>[280, 320, 600, 760, 1080, 1280]) {
      final columns = OceanWebLayout.catalogColumns(width);
      final gap = OceanWebLayout.catalogGap(width);
      final cardWidth = (width - gap * (columns - 1)) / columns;
      expect(cardWidth, greaterThan(120));
      expect(cardWidth * columns + gap * (columns - 1), closeTo(width, .01));
    }
  });

  testWidgets('el menú web navega con las cuatro opciones visibles', (tester) async {
    int? chosen;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            height: 450,
            width: 216,
            child: OceanWebNavigation(selectedIndex: 0, onSelected: (i) => chosen = i),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Explorar'), findsOneWidget);
    expect(find.text('Favoritos'), findsOneWidget);
    expect(find.text('Mis citas'), findsOneWidget);
    expect(find.text('Cuenta'), findsOneWidget);
    await tester.tap(find.text('Mis citas'));
    expect(chosen, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el menú se desplaza cuando la ventana es baja', (tester) async {
    int? chosen;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            height: 180,
            width: 216,
            child: OceanWebNavigation(selectedIndex: 0, onSelected: (i) => chosen = i),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenta'));
    expect(chosen, 3);
    expect(tester.takeException(), isNull);
  });
}
