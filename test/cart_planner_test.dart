import 'package:flutter_test/flutter_test.dart';
import 'package:ocean_spa/features/cart/cart_planner.dart';
import 'package:ocean_spa/features/catalog/data/catalog_service.dart';
import 'package:ocean_spa/features/catalog/presentation/widgets/service_availability.dart';

CatalogItem item(String id,int minutes,int? price,{bool quote=false}) => CatalogItem(
  id:id,name:id,category:'Test',description:'',minutes:minutes,priceCents:price,isQuote:quote,imageUrl:null);
ServiceSlot slot(String loc,int hour,int minute) => ServiceSlot(
  specialistId:'s',specialistName:'Especialista',locationId:loc,address:'',startsAt:DateTime.utc(2027,1,1,hour,minute),
  startLabel:'',endLabel:'');
void main() {
  final now=DateTime.utc(2026,12,1);
  final a=CartLine(1,item('a',60,2500));
  final b=CartLine(2,item('b',30,1500));
  test('sumas en céntimos y no inventa cotización',(){
    expect(cartTotal([a,b]),4000);
    expect(cartTotal([a,CartLine(3,item('q',20,null,quote:true))]),isNull);
  });
  test('visita consecutiva en el mismo local',(){
    final plans=planCart([a,b],{
      'a':[slot('L',14,0)],
      'b':[slot('otro',15,0),slot('L',14,30),slot('L',15,0)],
    },now:now);
    expect(plans,hasLength(1));
    expect(plans.single.last.slot.startsAt,DateTime.utc(2027,1,1,15,0));
    expect(plans.single.last.slot.locationId,'L');
  });
  test('descarta intervalos solapados, fechas pasadas y locales diferentes',(){
    expect(planCart([a,b],{'a':[slot('L',14,0)],'b':[slot('L',14,30),slot('otro',15,0)]},now:now),isEmpty);
    expect(planCart([a,b],{'a':[slot('L',14,0)],'b':[slot('L',15,0)]},now:DateTime.utc(2027,1,1,14,0)),isEmpty);
  });
}
