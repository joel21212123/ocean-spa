import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/auth/presentation/animations/ocean_web_entrance.dart';

double opacityOf(WidgetTester tester, Key key) =>
    tester.widget<Opacity>(find.descendant(
      of: find.byKey(key), matching: find.byType(Opacity),
    ).first).opacity;

void main() {
  testWidgets('aparece progresivamente y termina visible', (tester) async {
    const key = ValueKey('web-entrance');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: OceanWebEntrance(
      key: key, child: Text('Ocean'),
    ))));
    expect(opacityOf(tester, key), closeTo(.18, .001));
    await tester.pump(const Duration(milliseconds: 400));
    expect(opacityOf(tester, key), inExclusiveRange(.18, 1));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, key), 1);
  });

  testWidgets('el panel de formulario entra después del panel de marca', (tester) async {
    const first = ValueKey('brand');
    const second = ValueKey('form');
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Column(children: [
      OceanWebEntrance(key: first, child: Text('Marca')),
      OceanWebEntrance(key: second, delayFraction: .22, child: Text('Formulario')),
    ]))));
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacityOf(tester, first), greaterThan(opacityOf(tester, second)));
    await tester.pumpAndSettle();
    expect(opacityOf(tester, first), 1);
    expect(opacityOf(tester, second), 1);
  });

  for (final preferences in [
    const MediaQueryData(disableAnimations: true),
    const MediaQueryData(accessibleNavigation: true),
  ]) {
    testWidgets('respeta preferencias de accesibilidad ${preferences.disableAnimations}', (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: MediaQuery(
        data: preferences, child: const OceanWebEntrance(child: Text('Acceso')),
      ))));
      expect(find.text('Acceso'), findsOneWidget);
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
    });
  }

  testWidgets('un cambio de estado no reinicia la entrada terminada', (tester) async {
    const key = ValueKey('entrance-rebuild');
    late StateSetter update;
    var step = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) {
        update = setState;
        return OceanWebEntrance(key: key, child: Text('Estado $step'));
      },
    ))));
    await tester.pumpAndSettle();
    update(() => step++);
    await tester.pump();
    expect(find.text('Estado 1'), findsOneWidget);
    expect(opacityOf(tester, key), 1);
  });
}
