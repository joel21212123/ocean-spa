import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/presentation/controllers/ctrl_api_session.dart';
import 'appointment_reminders.dart';
import 'push_device.dart';

class RemotePushEntry extends StatelessWidget {
  const RemotePushEntry({super.key});
  @override
  Widget build(BuildContext context) => !OceanPushDevice.supported ? const SizedBox.shrink() : ListTile(
    contentPadding:EdgeInsets.zero,leading:const Icon(Icons.notifications_active_outlined),
    title:const Text('Avisos de este dispositivo'),subtitle:const Text('Recordatorios y promociones voluntarias'),
    trailing:const Icon(Icons.chevron_right),
    onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PushSettingsScreen())),
  );
}

class PushSettingsScreen extends ConsumerStatefulWidget {
  const PushSettingsScreen({super.key});
  @override ConsumerState<PushSettingsScreen> createState()=>_PushSettingsState();
}
class _PushSettingsState extends ConsumerState<PushSettingsScreen> {
  bool _appointments=false,_promotions=false,_busy=true;
  String? _message;
  @override void initState(){super.initState();_load();}
  Future<void> _load()async{
    try{
      await ref.read(apiSessionProvider.future);
      final settings=await OceanPushDevice.preferences();
      if(mounted)setState((){_appointments=settings.appointments;_promotions=settings.promotions;});
    }catch(_){if(mounted)setState(()=>_message='No se pudo confirmar la configuración actual. Puedes reintentar.');}
    finally{if(mounted)setState(()=>_busy=false);}
  }
  Future<void> _save()async{
    if(_busy)return;
    setState((){_busy=true;_message=null;});
    try{
      await ref.read(apiSessionProvider.future);
      if(_appointments||_promotions){
        await OceanPushDevice.activate(PushDevicePreferences(appointments:_appointments,promotions:_promotions));
        if(_appointments)await AppointmentReminders.cancelAll();
        if(mounted)setState(()=>_message='Preferencias confirmadas para este dispositivo.');
      }else{
        final ok=await OceanPushDevice.disable();
        if(mounted)setState(()=>_message=ok?'Avisos remotos desactivados.':'No pudimos confirmar la desactivación. Reintenta con conexión.');
      }
    }catch(e){
      if(mounted) {
        setState(()=>_message=e is StateError?e.message.toString():
          'No se pudo confirmar. Revisa los permisos del dispositivo y el consentimiento de promociones en Cuenta.');
      }
    }finally{if(mounted)setState(()=>_busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Avisos del dispositivo')),
    body:!OceanPushDevice.supported?const Center(child:Text('Avisos remotos aún no disponibles en esta plataforma.')):
      SafeArea(child:Align(alignment:Alignment.topCenter,child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:680),
        child:ListView(padding:const EdgeInsets.all(18),children:[
          Text('Elige qué recibir',style:Theme.of(context).textTheme.headlineSmall),
          const Text('Ocean no enviará avisos sin permiso. Puedes retirarlo en cualquier momento.'),
          const SizedBox(height:12),
          SwitchListTile(title:const Text('Recordatorios de citas'),
            subtitle:const Text('Aviso cuando se acerque una cita confirmada. Al activarlo se retiran recordatorios locales programados.'),
            value:_appointments,onChanged:_busy?null:(v)=>setState(()=>_appointments=v)),
          SwitchListTile(title:const Text('Promociones'),
            subtitle:const Text('Solo si también consentiste promociones en Preferencias personales.'),
            value:_promotions,onChanged:_busy?null:(v)=>setState(()=>_promotions=v)),
          const SizedBox(height:12),
          FilledButton.icon(onPressed:_busy?null:_save,icon:const Icon(Icons.save_outlined),label:const Text('Guardar preferencias')),
          const SizedBox(height:8),
          OutlinedButton(onPressed:_busy?null:(){setState((){_appointments=false;_promotions=false;});_save();},
            child:const Text('Desactivar avisos remotos')),
          if(_busy)const LinearProgressIndicator(),
          if(_message!=null)Padding(padding:const EdgeInsets.all(12),child:Semantics(liveRegion:true,child:Text(_message!))),
          const Text('Los avisos dependen de conexión, permisos del sistema y el programador del servidor. Consulta siempre Mis citas para confirmar el horario.'),
        ]),
      ))),
  );
}
