import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../appointments/presentation/appointments_screen.dart';
import '../auth/presentation/controllers/ctrl_api_session.dart';

const oceanNotificationCenter = bool.fromEnvironment('OCEAN_PROFILE_PREFERENCES') &&
    bool.fromEnvironment('OCEAN_NOTIFICATION_CENTER');
const oceanAvailabilityWatches=oceanNotificationCenter &&
    bool.fromEnvironment('OCEAN_AVAILABILITY_WATCHES');

final oceanWatchListProvider=FutureProvider.autoDispose<List<Map<String,dynamic>>>((ref)async{
  if(!oceanAvailabilityWatches)return [];
  final uid=ref.watch(bookingIdentityProvider).asData?.value;
  if(uid==null)return [];
  await ref.watch(apiSessionProvider.future);
  if(FirebaseAuth.instance.currentUser?.uid!=uid)throw StateError('La sesión cambió.');
  final result=await Supabase.instance.client.rpc('ocean_watch_list').timeout(const Duration(seconds:20));
  if(FirebaseAuth.instance.currentUser?.uid!=uid)throw StateError('La sesión cambió.');
  return (result as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
});


final oceanNoticeProvider=FutureProvider.autoDispose<List<Map<String,dynamic>>>((ref) async{
  if(!oceanNotificationCenter)return [];
  final uid=ref.watch(bookingIdentityProvider).asData?.value;
  if(uid==null)return [];
  final timer=Timer(const Duration(seconds:60),ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  await ref.watch(apiSessionProvider.future);
  if(FirebaseAuth.instance.currentUser?.uid!=uid)throw StateError('La sesión cambió.');
  final data=await Supabase.instance.client.rpc('ocean_notification_feed').timeout(const Duration(seconds:25));
  if(FirebaseAuth.instance.currentUser?.uid!=uid)throw StateError('La sesión cambió.');
  return (data as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
});

void _open(BuildContext context,WidgetRef ref){
  ref.invalidate(oceanNoticeProvider);
  Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const NotificationCenterScreen()));
}

class NotificationCenterButton extends ConsumerWidget{
  const NotificationCenterButton({super.key});
  @override Widget build(BuildContext context,WidgetRef ref){
    if(!oceanNotificationCenter)return const SizedBox.shrink();
    final unread=ref.watch(oceanNoticeProvider).asData?.value.where((r)=>r['is_read']!=true).length??0;
    return IconButton(tooltip:'Avisos de Ocean ($unread sin leer)',onPressed:()=>_open(context,ref),
      icon:Badge(isLabelVisible:unread>0,label:Text('$unread'),child:const Icon(Icons.notifications_none_rounded)));
  }
}
class NotificationCenterEntry extends ConsumerWidget{
  const NotificationCenterEntry({super.key});
  @override Widget build(BuildContext context,WidgetRef ref)=>!oceanNotificationCenter?const SizedBox.shrink():
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.notifications_none),
      title:const Text('Centro de avisos'),subtitle:const Text('Citas, cambios y promociones'),
      trailing:const Icon(Icons.chevron_right),onTap:()=>_open(context,ref));
}
class NotificationCenterScreen extends ConsumerStatefulWidget{
  const NotificationCenterScreen({super.key});
  @override ConsumerState<NotificationCenterScreen> createState()=>_NoticeState();
}
class _NoticeState extends ConsumerState<NotificationCenterScreen>{
  final _uid=FirebaseAuth.instance.currentUser?.uid;
  final _loading=<String>{};
  bool get _identity=>_uid!=null&&FirebaseAuth.instance.currentUser?.uid==_uid;
  Future<void> _read(String key)async{
    if(!_identity||_loading.contains(key))return;
    setState(()=>_loading.add(key));
    try{
      await ref.read(apiSessionProvider.future);
      if(!mounted||!_identity)return;
      await Supabase.instance.client.rpc('ocean_notification_read',params:{'p_key':key}).timeout(const Duration(seconds:20));
      if(mounted&&_identity)ref.invalidate(oceanNoticeProvider);
    }catch(_){
      if(mounted&&_identity)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No pudimos actualizar este aviso. Reintenta.')));
    }finally{if(mounted)setState(()=>_loading.remove(key));}
  }
  Future<void> _cancelWatch(String id) async {
    if(!_identity||_loading.contains(id))return;
    setState(()=>_loading.add(id));
    try{
      await ref.read(apiSessionProvider.future);
      if(!mounted||!_identity)return;
      await Supabase.instance.client.rpc('ocean_watch_cancel',params:{'p_watch':id}).timeout(const Duration(seconds:20));
      if(mounted&&_identity){ref.invalidate(oceanWatchListProvider);ref.invalidate(oceanNoticeProvider);}
    }catch(_){
      if(mounted&&_identity)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('No pudimos retirar el aviso. Reintenta.')));
    }finally{if(mounted)setState(()=>_loading.remove(id));}
  }
  @override Widget build(BuildContext context){
    final notices=ref.watch(oceanNoticeProvider);
    return Scaffold(appBar:AppBar(title:const Text('Avisos de Ocean'),actions:[
      IconButton(tooltip:'Actualizar',onPressed:()=>ref.invalidate(oceanNoticeProvider),icon:const Icon(Icons.refresh))]),
      body:!oceanNotificationCenter||!_identity?const Center(child:Text('Acceso restringido.')):
        notices.when(
          loading:()=>const Center(child:CircularProgressIndicator()),
          error:(e,s)=>Center(child:TextButton(onPressed:()=>ref.invalidate(oceanNoticeProvider),child:const Text('No pudimos cargar los avisos. Reintentar'))),
          data:(rows)=>Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
          child:ListView(padding:const EdgeInsets.all(20),children:[
            Text('Mantente al día',style:Theme.of(context).textTheme.headlineSmall),
            const Text('Consulta avisos recientes. Las promociones dependen de tus preferencias. Esta bandeja no sustituye las notificaciones del dispositivo.'),
            const SizedBox(height:16),
            if(rows.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(24),child:Text('No hay nuevos avisos en este momento.'))),
            for(final r in rows)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
              crossAxisAlignment:CrossAxisAlignment.start,children:[
                ListTile(contentPadding:EdgeInsets.zero,
                  leading:Icon(r['kind']=='promotion'?Icons.local_offer_outlined:r['kind']=='change'?Icons.event_busy_outlined:r['kind']=='availability'?Icons.calendar_month_outlined:Icons.event_available),
                  title:Text(r['title'] as String,style:TextStyle(fontWeight:r['is_read']==true?FontWeight.normal:FontWeight.bold)),
                  subtitle:Text(r['body'] as String),
                  trailing:r['is_read']==true?const Icon(Icons.check):const Icon(Icons.circle,size:9)),
                Wrap(spacing:8,children:[
                  if(r['kind']=='appointment'||r['kind']=='change')TextButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const AppointmentsScreen())),child:const Text('Mis citas')),
                  if(r['kind']=='promotion'||r['kind']=='availability')TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Volver a Ocean')),
                  if(r['is_read']!=true)TextButton(onPressed:_loading.contains(r['notice_key'])?null:()=>_read(r['notice_key'] as String),child:const Text('Marcar leído')),
                ])
              ]))),
            if(oceanAvailabilityWatches) ...[
              const Divider(height:32),
              Text('Horarios que estoy observando',style:Theme.of(context).textTheme.titleLarge),
              const Text('Hasta cinco avisos de disponibilidad por cuenta. Se comprueba al abrir Ocean; no garantiza turnos.'),
              ref.watch(oceanWatchListProvider).when(
                loading:()=>const LinearProgressIndicator(),
                error:(e,s)=>TextButton(onPressed:()=>ref.invalidate(oceanWatchListProvider),child:const Text('Reintentar horarios observados')),
                data:(watches)=>watches.isEmpty?const Text('No has guardado avisos de horarios.'):Column(children:[
                  for(final watch in watches)Card(child:ListTile(
                    title:Text(watch['service'] as String),
                    subtitle:Text('${watch['day']} · ${watch['specialist']??'Cualquier especialista'}'),
                    trailing:IconButton(tooltip:'Retirar aviso',onPressed:_loading.contains(watch['id'])?null:()=>_cancelWatch(watch['id'] as String),icon:const Icon(Icons.delete_outline)),
                  )),
                ]),
              ),
            ],
          ])))),
    );
  }
}
