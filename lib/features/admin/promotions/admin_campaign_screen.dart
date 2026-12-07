import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/admin_catalog.dart';
import 'seasonal_campaigns.dart';

const oceanCampaignDrafts = bool.fromEnvironment('OCEAN_CAMPAIGN_DRAFTS');

DateTime _today() {
  final now=DateTime.now().toUtc().subtract(const Duration(hours:5));
  return DateTime(now.year,now.month,now.day);
}
String _date(DateTime d)=>'${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
String _money(int cents)=>'S/ ${(cents/100).toStringAsFixed(2)}';

class AdminCampaignButton extends StatelessWidget {
  const AdminCampaignButton({super.key});
  @override
  Widget build(BuildContext context)=>OutlinedButton.icon(
    onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const AdminCampaignScreen())),
    icon:const Icon(Icons.campaign_outlined),label:const Text('Preparar promociones'));
}
class AdminCampaignScreen extends ConsumerStatefulWidget {
  const AdminCampaignScreen({super.key});
  @override
  ConsumerState<AdminCampaignScreen> createState()=>_AdminCampaignState();
}
class _AdminCampaignState extends ConsumerState<AdminCampaignScreen> {
  final _uid=FirebaseAuth.instance.currentUser?.uid;
  final _title=TextEditingController();
  final _selected=<String>{};
  final _drafts=<Map<String,dynamic>>[];
  DateTime _from=_today(),_to=_today().add(const Duration(days:7));
  int _percent=10;
  bool _busy=false;
  String? _status;

  @override
  void dispose(){_title.dispose();super.dispose();}
  bool get _identity=>_uid!=null&&FirebaseAuth.instance.currentUser?.uid==_uid;

  void _idea(SeasonalIdea value){
    final start=value.eventDate.subtract(const Duration(days:21));
    setState((){_title.text='Promoción de ${value.name}'; _from=start.isBefore(_today())?_today():start;
      _to=value.eventDate.add(const Duration(days:2)); _status=null;});
  }
  Map<String,dynamic> _snapshot()=>{'title':_title.text.trim(),'service_ids':_selected.toList(),
    'discount_percent':_percent,'starts_on':_date(_from),'ends_on':_date(_to)};
  Future<void> _save()async{
    if(_busy||!_identity||_selected.isEmpty||_selected.length>100||_title.text.trim().isEmpty||_title.text.runes.length>100||_to.isBefore(_from)||
       ref.read(adminRoleProvider).asData?.value==null)return;
    final snapshot=_snapshot();
    setState((){_busy=true;_status=null;});
    try{
      if(oceanCampaignDrafts){
        await Supabase.instance.client.from('ocean_campaign_drafts').insert({'created_by':_uid!,...snapshot})
          .timeout(const Duration(seconds:20));
      }
      if(mounted&&_identity)setState((){
        _drafts.insert(0,snapshot);
        _status=oceanCampaignDrafts?'Borrador guardado. Todavía no está publicado.':'Borrador guardado en esta pantalla. No se ha publicado ni persistido.';
      });
    } catch(_){if(mounted)setState(()=>_status='No pudimos guardar el borrador. Reintenta.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _load()async{
    if(_busy||!_identity||!oceanCampaignDrafts||ref.read(adminRoleProvider).asData?.value==null)return;
    setState(()=>_busy=true);
    try{
      final rows=await Supabase.instance.client.from('ocean_campaign_drafts')
        .select('title,service_ids,discount_percent,starts_on,ends_on').order('created_at',ascending:false).limit(50)
        .timeout(const Duration(seconds:20));
      if(mounted&&_identity)setState((){_drafts.clear();_drafts.addAll(rows);_status='Borradores recuperados.';});
    }catch(_){if(mounted)setState(()=>_status='No pudimos consultar los borradores.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  void _reuse(Map<String,dynamic> draft, Set<String> eligible){
    final oldFrom=DateTime.parse(draft['starts_on'] as String);
    final oldTo=DateTime.parse(draft['ends_on'] as String);
    setState((){
      _title.text=draft['title'] as String;
      _percent=(draft['discount_percent'] as num).toInt();
      _selected.clear(); _selected.addAll((draft['service_ids'] as List).cast<String>().where(eligible.contains));
      _from=_today();_to=_from.add(Duration(days:oldTo.difference(oldFrom).inDays.clamp(0,365).toInt()));
      _status='Borrador reutilizado. Revisa servicios, precios y las nuevas fechas.';
    });
  }
  Future<void> _dates()async{
    final today=_today();
    final selected=await showDateRangePicker(context:context,firstDate:today,
      lastDate:today.add(const Duration(days:400)),initialDateRange:DateTimeRange(start:_from.isBefore(today)?today:_from,end:_to.isBefore(today)?today:_to));
    if(mounted&&selected!=null)setState((){_from=selected.start;_to=selected.end;});
  }

  @override
  Widget build(BuildContext context){
    final role=ref.watch(adminRoleProvider);
    if(role.isLoading)return const Scaffold(body:Center(child:CircularProgressIndicator()));
    if(!_identity||role.asData?.value==null)return Scaffold(appBar:AppBar(title:const Text('Promociones')),body:const Center(child:Text('Acceso restringido.')));
    final catalog=ref.watch(adminCatalogProvider);
    return Scaffold(appBar:AppBar(title:const Text('Promociones y temporadas')),
      body:catalog.when(
        loading:()=>const Center(child:CircularProgressIndicator()),
        error:(_,_)=>Center(child:TextButton(onPressed:()=>ref.invalidate(adminCatalogProvider),child:const Text('Reintentar catálogo'))),
        data:(data){
          final eligible=data.services.where((s)=>s['active']==true&&s['price_mode']!='quote'&&s['price_cents'] is num&&(s['price_cents'] as num)>=0).toList();
          final ids=eligible.map((s)=>s['id'] as String).toSet();
          final selectedValid=_selected.isNotEmpty&&_selected.every(ids.contains);
          return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:800),
            child:ListView(padding:const EdgeInsets.all(20),children:[
              Text('Ideas para esta temporada',style:Theme.of(context).textTheme.headlineSmall),
              const Text('Sugerencias de calendario. Tú decides cuándo, qué servicios y cuánto descontar.'),
              for(final idea in seasonalIdeas(_today()))
                Card(child:ListTile(leading:const Icon(Icons.event),title:Text(idea.name),subtitle:Text(_date(idea.eventDate)),
                  trailing:TextButton(onPressed:_busy?null:()=>_idea(idea),child:const Text('Usar')))),
              const SizedBox(height:20),
              TextField(controller:_title,enabled:!_busy,maxLength:100,decoration:const InputDecoration(labelText:'Nombre de campaña')),
              OutlinedButton.icon(onPressed:_busy?null:_dates,icon:const Icon(Icons.date_range),label:Text('${_date(_from)} al ${_date(_to)}')),
              Text('Descuento: $_percent %',style:Theme.of(context).textTheme.titleMedium),
              Slider(min:1,max:90,divisions:89,label:'$_percent %',value:_percent.toDouble(),onChanged:_busy?null:(value)=>setState(()=>_percent=value.round())),
              const Text('Selecciona los servicios de precio fijo'),
              if(eligible.isEmpty)const Text('Aún no hay servicios elegibles.'),
              for(final s in eligible)
                CheckboxListTile(value:_selected.contains(s['id']),title:Text(s['name'] as String),
                  subtitle:Text('${_money((s['price_cents'] as num).toInt())} → ${_money(previewCampaignPrice((s['price_cents'] as num).toInt(),_percent))} (estimación)'),
                  onChanged:_busy?null:(v)=>setState((){if(v==true){_selected.add(s['id'] as String);}else{_selected.remove(s['id']);}})),
              const Text('Vista previa: los precios no cambian y no se envían avisos hasta validar el motor de promociones de Ocean.'),
              FilledButton.icon(onPressed:_busy||!selectedValid?null:_save,icon:const Icon(Icons.save_outlined),label:const Text('Guardar borrador')),
              if(_busy)const LinearProgressIndicator(),
              if(_status!=null)Text(_status!),
              const Divider(height:32),
              Text('Reutilizar campañas',style:Theme.of(context).textTheme.titleLarge),
              if(oceanCampaignDrafts)OutlinedButton(onPressed:_busy?null:_load,child:const Text('Cargar borradores guardados')),
              if(_drafts.isEmpty)const Text('Cuando prepares un borrador, podrás volver a usarlo.'),
              for(final d in _drafts)Card(child:ListTile(title:Text(d['title'] as String),subtitle:Text('${d['discount_percent']} % · ${d['starts_on']} a ${d['ends_on']}'),
                trailing:TextButton(onPressed:_busy?null:()=>_reuse(d,ids),child:const Text('Reutilizar')))),
            ])));
        }));
  }
}
