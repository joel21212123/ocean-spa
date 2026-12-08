import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/admin/promotions/seasonal_campaigns.dart';
void main(){
  test('diciembre sugiere Navidad y el año siguiente',(){
    final events=seasonalIdeas(DateTime(2026,12,7));
    expect(events.first.name,'Navidad');
    expect(events[1].name,'Año Nuevo');
    expect(events[1].eventDate.year,2027);
  });
  test('día de la madre es el segundo domingo',(){
    final ideas=seasonalIdeas(DateTime(2027,4,1));
    expect(ideas.first.eventDate,DateTime(2027,5,9));
  });
  test('descuento calcula céntimos y rechaza porcentaje inválido',(){
    expect(previewCampaignPrice(13000,20),10400);
    expect(previewCampaignPrice(101,50),51);
    expect(previewCampaignPrice(999,15),850);
    expect(()=>previewCampaignPrice(5000,100),throwsArgumentError);
  });
}
