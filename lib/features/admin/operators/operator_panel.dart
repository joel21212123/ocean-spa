import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../data/admin_catalog.dart';

const oceanOperatorRoles = bool.fromEnvironment('OCEAN_OPERATOR_ROLES');

Future<dynamic> _rpc(String method, String uid, [Map<String,dynamic> params=const {}]) async {
  if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('La sesión cambió.');
  final result = await Supabase.instance.client.rpc(method, params:params).timeout(const Duration(seconds:25));
  if (FirebaseAuth.instance.currentUser?.uid != uid) throw StateError('La sesión cambió.');
  return result;
}
String _error(Object e) => e is PostgrestException && (e.code=='22023'||e.code=='42501')
  ? e.message : 'No pudimos confirmar el resultado. Actualiza antes de reintentar.';
DateTime _today(){
  final d=DateTime.now().toUtc().subtract(const Duration(hours:5));
  return DateTime(d.year,d.month,d.day);
}
String _date(DateTime d)=>'${d.year}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
String _hour(dynamic value){
  final d=DateTime.tryParse(value as String? ?? '')?.toUtc().subtract(const Duration(hours:5));
  return d==null?'': '${d.hour.toString().padLeft(2,'0')}:${d.minute.toString().padLeft(2,'0')}';
}
String _role(dynamic role)=>role=='reception'?'Recepción':'Especialista';
String _status(dynamic value)=>switch(value){
  'confirmed'=>'Confirmada','completed'=>'Atendida','cancelled'=>'Cancelada',
  'pending_quote'=>'Por cotizar','pending_payment'=>'Pendiente de pago','expired'=>'Vencida',_=>value?.toString()??'',
};
String _payment(Map<String,dynamic> r){
  final s=r['payment_status'];
  if(s=='captured')return r['payment_provider']=='local'?'Pagado en local':'Pagado online';
  if(s=='authorized')return 'Pago autorizado, por confirmar';
  if(s=='refunded'||s=='partially_refunded')return 'Reembolso / revisar';
  return 'Sin pago confirmado';
}
final oceanOperatorProvider=FutureProvider.autoDispose<Map<String,dynamic>?>((ref)async{
  if(!oceanOperatorRoles)return null;
  final timer=Timer(const Duration(seconds:45),ref.invalidateSelf);ref.onDispose(timer.cancel);
  final user=ref.watch(adminIdentityProvider).asData?.value;
  if(user==null)return null;
  await ref.watch(apiSessionProvider.future);
  final value=await _rpc('ocean_operator_me',user.uid);
  return value==null?null:Map<String,dynamic>.from(value as Map);
});

class OperatorEntry extends ConsumerWidget{
  const OperatorEntry({super.key});
  @override
  Widget build(BuildContext context,WidgetRef ref){
    if(!oceanOperatorRoles)return const SizedBox.shrink();
    return ref.watch(oceanOperatorProvider).when(
      loading:()=>const SizedBox.shrink(),
      error:(e,s)=>TextButton(onPressed:()=>ref.invalidate(oceanOperatorProvider),child:const Text('Actualizar perfil operativo')),
      data:(r)=>r==null?const SizedBox.shrink():ListTile(
        contentPadding:EdgeInsets.zero,leading:const Icon(Icons.badge_outlined),
        title:Text('Panel de ${_role(r['role']).toLowerCase()}'),
        subtitle:const Text('Agenda y disponibilidad'),
        trailing:const Icon(Icons.chevron_right),
        onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const OperatorAgendaScreen()))));
  }
}

class OperatorAgendaScreen extends ConsumerStatefulWidget{
  const OperatorAgendaScreen({super.key});
  @override ConsumerState<OperatorAgendaScreen> createState()=>_OperatorAgendaState();
}
class _OperatorAgendaState extends ConsumerState<OperatorAgendaScreen>{
  final _uid=FirebaseAuth.instance.currentUser?.uid;
  DateTime _day=_today();
  late Future<List<Map<String,dynamic>>> _future;
  bool _busy=false;
  String? _message;
  @override void initState(){super.initState();_future=_load();}
  Future<List<Map<String,dynamic>>> _load()async{
    await ref.read(apiSessionProvider.future);
    if(!mounted||_uid==null)throw StateError('Sesión inválida');
    final rows=await _rpc('ocean_operator_agenda',_uid!,{'p_day':_date(_day)});
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }
  void _refresh(){if(mounted)setState(()=>_future=_load());}
  Future<void> _pause(int minutes)async{
    if(_busy||_uid==null)return;
    setState((){_busy=true;_message=null;});
    try{
      await ref.read(apiSessionProvider.future);
      if(!mounted)return;
      await _rpc('ocean_operator_pause',_uid!,{'p_minutes':minutes});
      if(mounted)setState(()=>_message=minutes==0?'Pausa propia retirada. El horario sigue sujeto a turnos y bloqueos del spa.':'Pausa guardada por $minutes minutos.');
    }catch(e){if(mounted)setState(()=>_message=_error(e));}
    finally{
      if(mounted){setState(()=>_busy=false);ref.invalidate(oceanOperatorProvider);_refresh();}
    }
  }
  Future<void> _pick()async{
    final today=_today();
    final d=await showDatePicker(context:context,initialDate:_day,
      firstDate:today.subtract(const Duration(days:31)),lastDate:today.add(const Duration(days:90)));
    if(mounted&&d!=null){_day=d;_refresh();}
  }
  @override Widget build(BuildContext context){
    final profile=ref.watch(oceanOperatorProvider);
    final r=profile.asData?.value;
    final specialist=r?['role']=='specialist';
    return Scaffold(appBar:AppBar(title:Text(r==null?'Mi agenda':_role(r['role']))),
      body:!oceanOperatorRoles||_uid==null||FirebaseAuth.instance.currentUser?.uid!=_uid
        ?const Center(child:Text('Acceso restringido.'))
        :profile.isLoading&&r==null?const Center(child:CircularProgressIndicator())
        :r==null?const Center(child:Text('Perfil operativo no disponible.'))
        :Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
          child:ListView(padding:const EdgeInsets.all(20),children:[
            Text(specialist?'Tu agenda · ${r['specialist_name']}':'Agenda del spa',style:Theme.of(context).textTheme.headlineSmall),
            const Text('Horario de Perú · consulta de citas y estados.'),
            if(specialist)...[
              const SizedBox(height:12),
              Text(r['pause_until']==null?'Sin pausa personal activa':'Pausa hasta las ${_hour(r['pause_until'])}'),
              const Text('Puedes bloquear temporalmente nuevos turnos si no hay citas confirmadas en ese periodo. No cancela citas existentes.'),
              Wrap(spacing:8,runSpacing:8,children:[
                for(final mins in [30,60,120]) OutlinedButton(onPressed:_busy?null:()=>_pause(mins),child:Text('Pausa $mins min')),
                TextButton(onPressed:_busy?null:()=>_pause(0),child:const Text('Retirar mi pausa')),
              ]),
            ],
            if(_message!=null)Text(_message!),
            if(_busy)const LinearProgressIndicator(),
            Row(children:[
              Expanded(child:OutlinedButton.icon(onPressed:_busy?null:_pick,icon:const Icon(Icons.calendar_today),label:Text(_date(_day)))),
              IconButton(tooltip:'Actualizar',onPressed:_busy?null:(){ref.invalidate(oceanOperatorProvider);_refresh();},icon:const Icon(Icons.refresh)),
            ]),
            FutureBuilder<List<Map<String,dynamic>>>(future:_future,builder:(context,snapshot){
              if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
              if(snapshot.hasError)return TextButton(onPressed:_refresh,child:Text(_error(snapshot.error!)));
              final rows=snapshot.data??[];
              if(rows.isEmpty)return const Padding(padding:EdgeInsets.all(24),child:Text('No hay citas ese día.'));
              return Column(children:[
                for(final a in rows)Card(child:ListTile(
                  leading:const Icon(Icons.event_note_outlined),
                  title:Text('${_hour(a['starts_at'])} – ${_hour(a['ends_at'])} · ${a['service']}'),
                  subtitle:Text('${_status(a['status'])}\n${specialist?'':"${a['client']} · ${a['specialist']}\n${_payment(a)}"}'),
                )),
              ]);
            }),
          ]))));
  }
}

class OperatorAdminScreen extends ConsumerStatefulWidget{
  const OperatorAdminScreen({super.key});
  @override ConsumerState<OperatorAdminScreen> createState()=>_OperatorAdminState();
}
class _OperatorAdminState extends ConsumerState<OperatorAdminScreen>{
  final _uid=FirebaseAuth.instance.currentUser?.uid;
  final _target=TextEditingController();
  String _roleValue='reception';
  String? _specialist;
  bool _busy=false;
  String? _message;
  late Future<List<Map<String,dynamic>>> _future;
  @override void initState(){super.initState();_future=_load();}
  @override void dispose(){_target.dispose();super.dispose();}
  Future<List<Map<String,dynamic>>> _load()async{
    await ref.read(apiSessionProvider.future);
    if(!mounted||_uid==null)throw StateError('Sesión inválida.');
    final rows=await _rpc('ocean_operator_list',_uid!);
    return (rows as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
  }
  Future<void> _save(String uid,String role,String? specialist,bool active)async{
    if(_busy||_uid==null||uid.trim().isEmpty||ref.read(adminRoleProvider).asData?.value!='owner')return;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(active?'Vincular perfil operativo':'Revocar perfil operativo'),
      content:Text(active?'Se asignará ${_role(role)} a la cuenta indicada. No adquiere acceso administrativo.':'La cuenta dejará de acceder a la agenda operativa.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Volver')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirmar'))]));
    if(!mounted||confirmed!=true||_busy||ref.read(adminRoleProvider).asData?.value!='owner')return;
    setState((){_busy=true;_message=null;});
    try{
      await ref.read(apiSessionProvider.future);
      if(!mounted)return;
      await _rpc('ocean_operator_assign',_uid!,{'p_uid':uid.trim(),'p_role':role,'p_specialist':specialist,'p_active':active});
      if(mounted)setState(()=>_message='Permisos actualizados.');
    }catch(e){if(mounted)setState(()=>_message=_error(e));}
    finally{if(mounted)setState((){_busy=false;_future=_load();});}
  }
  @override Widget build(BuildContext context){
    final role=ref.watch(adminRoleProvider).asData?.value;
    final catalog=ref.watch(adminCatalogProvider);
    final specialists=catalog.asData?.value.specialists.where((s)=>s['active']==true).toList()??[];
    final valid=specialists.any((s)=>s['id']==_specialist);
    return Scaffold(appBar:AppBar(title:const Text('Perfiles operativos')),
      body:!oceanOperatorRoles||role!='owner'||FirebaseAuth.instance.currentUser?.uid!=_uid
      ?const Center(child:Text('Acceso exclusivo del propietario.'))
      :Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
        child:ListView(padding:const EdgeInsets.all(20),children:[
          Text('Vincular una cuenta',style:Theme.of(context).textTheme.headlineSmall),
          const Text('El trabajador debe registrarse y completar su perfil. Copia el identificador de Cuenta y vincúlalo aquí. No compartas contraseñas.'),
          const SizedBox(height:12),
          TextField(controller:_target,enabled:!_busy,decoration:const InputDecoration(labelText:'Identificador de cuenta (UID)')),
          const SizedBox(height:8),
          Wrap(spacing:8,children:[for(final value in ['reception','specialist'])ChoiceChip(
            label:Text(_role(value)),selected:_roleValue==value,onSelected:_busy?null:(_)=>setState((){_roleValue=value;_specialist=null;}))]),
          if(_roleValue=='specialist')DropdownButton<String>(
            isExpanded:true,value:valid?_specialist:null,hint:const Text('Seleccionar especialista'),
            items:[for(final s in specialists)DropdownMenuItem(value:s['id'] as String,child:Text(s['display_name'] as String))],
            onChanged:_busy?null:(v)=>setState(()=>_specialist=v)),
          const SizedBox(height:10),
          FilledButton(onPressed:_busy||(_roleValue=='specialist'&&!valid)?null:()=>_save(_target.text,_roleValue,_specialist,true),child:const Text('Asignar perfil')),
          if(_busy)const LinearProgressIndicator(),
          if(_message!=null)Text(_message!),
          const Divider(height:32),
          Text('Cuentas vinculadas',style:Theme.of(context).textTheme.titleLarge),
          TextButton(onPressed:_busy?null:()=>setState(()=>_future=_load()),child:const Text('Actualizar permisos')),
          FutureBuilder<List<Map<String,dynamic>>>(future:_future,builder:(context,snapshot){
            if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
            if(snapshot.hasError)return Text(_error(snapshot.error!));
            return Column(children:[
              for(final r in snapshot.data??[])Card(child:SwitchListTile(
                title:Text(r['name'] as String),
                subtitle:Text('${_role(r['role'])} · ${r['specialist_name']??'Agenda general'}'),
                value:r['active']==true,
                onChanged:_busy?null:(active)=>_save(r['user_id'] as String,r['role'] as String,r['specialist_id'] as String?,active))),
            ]);
          }),
        ]))));
  }
}
