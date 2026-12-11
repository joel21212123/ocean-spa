import '../catalog/data/catalog_service.dart';
import '../catalog/presentation/widgets/service_availability.dart';

class CartLine {
  const CartLine(this.key, this.item);
  final int key;
  final CatalogItem item;
}

class PlannedService {
  const PlannedService(this.line, this.slot);
  final CartLine line;
  final ServiceSlot slot;
  DateTime get end => slot.startsAt.add(Duration(minutes: line.item.minutes));
}

/// El precio publicado es informativo hasta la revalidación en servidor.
int? cartTotal(Iterable<CartLine> lines) {
  var total = 0;
  for (final line in lines) {
    final cents = line.item.priceCents;
    if (line.item.isQuote || cents == null || cents < 0) return null;
    total += cents;
  }
  return total;
}

/// Calcula visitas continuas, en el mismo local y fecha, en el orden elegido.
/// Cada opción proviene de disponibilidad real de su servicio; no retiene cupos.
List<List<PlannedService>> planCart(
  List<CartLine> lines,
  Map<String, List<ServiceSlot>> slots, {
  required DateTime now,
  int limit = 12,
}) {
  if (lines.isEmpty || lines.length > 8 || limit <= 0 ||
      lines.any((line) => line.item.minutes <= 0)) {
    return [];
  }
  String key(String location, DateTime time) =>
      '$location|${time.toUtc().millisecondsSinceEpoch}';
  final indexed = <Map<String, ServiceSlot>>[];
  for (final line in lines) {
    final map = <String, ServiceSlot>{};
    final candidates = (slots[line.item.id] ?? []).where(
      (slot) => slot.startsAt.isAfter(now),
    ).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    for (final slot in candidates) {
      map.putIfAbsent(key(slot.locationId, slot.startsAt), () => slot);
    }
    indexed.add(map);
  }
  final plans = <List<PlannedService>>[];
  for (final start in indexed.first.values) {
    final plan = <PlannedService>[];
    var next = start.startsAt;
    bool valid = true;
    for (int index = 0; index < lines.length; index++) {
      final slot = indexed[index][key(start.locationId, next)];
      if (slot == null) { valid = false; break; }
      final step = PlannedService(lines[index], slot);
      plan.add(step);
      next = step.end;
    }
    final peruStart = start.startsAt.toUtc().subtract(const Duration(hours: 5));
    final peruEnd = next.toUtc().subtract(const Duration(hours: 5));
    if (valid && peruStart.year == peruEnd.year && peruStart.month == peruEnd.month &&
        peruStart.day == peruEnd.day) {
      plans.add(List.unmodifiable(plan));
      if (plans.length >= limit) break;
    }
  }
  return plans;
}
