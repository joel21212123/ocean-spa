import 'package:flutter/material.dart';

/// Reglas de anchura para el navegador; las pantallas nativas no las utilizan.
abstract final class OceanWebLayout {
  static const desktopBreakpoint = 950.0;
  static const maxContentWidth = 1280.0;

  static bool isDesktop(double width) => width >= desktopBreakpoint;

  static int catalogColumns(double availableWidth) {
    if (availableWidth < 300) return 1;
    if (availableWidth < 760) return 2;
    if (availableWidth < 1080) return 3;
    return 4;
  }

  static double catalogGap(double availableWidth) =>
      availableWidth < 600 ? 12 : 20;
}

/// Navegación permanente; la selección sigue perteneciendo a SessionHomeScreen.
class OceanWebNavigation extends StatelessWidget {
  const OceanWebNavigation({
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int>? onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      child: SizedBox(
        width: 216,
        height: box.maxHeight < 400 ? 400 : box.maxHeight,
        child: NavigationRail(
    extended: true,
    minExtendedWidth: 216,
    backgroundColor: Colors.white,
    indicatorColor: const Color(0xFFF2EAF0),
    groupAlignment: -1,
    leading: const Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Text(
        'TU ESPACIO OCEAN',
        style: TextStyle(
          color: Color(0xFF76546F),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      ),
    ),
    selectedIndex: selectedIndex,
    onDestinationSelected: onSelected,
    destinations: const [
      NavigationRailDestination(
        icon: Icon(Icons.search_rounded),
        selectedIcon: Icon(Icons.travel_explore_rounded),
        label: Text('Explorar'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.favorite_border_rounded),
        selectedIcon: Icon(Icons.favorite_rounded),
        label: Text('Favoritos'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.calendar_today_outlined),
        selectedIcon: Icon(Icons.event_available),
        label: Text('Mis citas'),
      ),
      NavigationRailDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: Text('Cuenta'),
      ),
    ],
        ),
      ),
    ),
  );
}
