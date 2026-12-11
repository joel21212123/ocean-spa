class SeasonalIdea {
  const SeasonalIdea(this.name, this.eventDate);
  final String name;
  final DateTime eventDate;
}

DateTime _nthSunday(int year, int month, int ordinal) {
  final first = DateTime(year, month);
  return first.add(Duration(days: (DateTime.sunday-first.weekday+7)%7 + (ordinal-1)*7));
}

/// Reglas explícitas, no precios automáticos ni perfiles sensibles.
List<SeasonalIdea> seasonalIdeas(DateTime peruToday) {
  final today = DateTime(peruToday.year, peruToday.month, peruToday.day);
  final events = <SeasonalIdea>[];
  for (final year in [today.year,today.year+1]) {
    events.addAll([
      SeasonalIdea('Año Nuevo',DateTime(year,1,1)),
      SeasonalIdea('San Valentín',DateTime(year,2,14)),
      SeasonalIdea('Día de la Madre',_nthSunday(year,5,2)),
      SeasonalIdea('Día del Padre',_nthSunday(year,6,3)),
      SeasonalIdea('Fiestas Patrias',DateTime(year,7,28)),
      SeasonalIdea('Halloween',DateTime(year,10,31)),
      SeasonalIdea('Navidad',DateTime(year,12,25)),
    ]);
  }
  final upcoming = events.where((e)=>!e.eventDate.add(const Duration(days:2)).isBefore(today)).toList()
    ..sort((a,b)=>a.eventDate.compareTo(b.eventDate));
  return upcoming.take(3).toList();
}

/// Previsualización en céntimos: servidor debe decidir el precio definitivo.
int previewCampaignPrice(int cents,int percent) {
  if (cents<0 || percent<1 || percent>90) throw ArgumentError('Precio o descuento inválido');
  // book_service trunca el descuento, no redondea el precio final.
  return cents - (cents*percent)~/100;
}
