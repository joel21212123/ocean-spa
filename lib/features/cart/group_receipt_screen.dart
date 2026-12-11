import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/presentation/controllers/ctrl_api_session.dart';
import '../../core/network/api_config.dart';
import 'group_payment_ui_policy.dart';

const oceanGroupReceipts = bool.fromEnvironment('OCEAN_GROUP_BOOKING') &&
    bool.fromEnvironment('OCEAN_GROUP_RECEIPTS');
// Requires migration 13 AND the backend group flag. Never enabled in demo.
const oceanGroupOnline = oceanGroupReceipts &&
    bool.fromEnvironment('OCEAN_GROUP_ONLINE') &&
    !bool.fromEnvironment('OCEAN_DEMO');

String _money(dynamic cents) => cents is num
    ? 'S/ ${(cents / 100).toStringAsFixed(2)}'
    : 'Por confirmar';

String _status(String value) => switch (value) {
  'confirmed' => 'Confirmada',
  'completed' => 'Atendida',
  'cancelled' => 'Cancelada',
  'expired' => 'Vencida',
  'pending_payment' => 'Pendiente de pago',
  'pending_quote' => 'Pendiente de cotización',
  _ => value,
};

String _linePayment(dynamic value) {
  final p = value is Map ? value : const {};
  if(p['disputed']==true)return 'Pago en revisión';
  if(p['paymentStatus']=='refunded')return 'Pago devuelto';
  if(p['paymentStatus']=='partially_refunded')return 'Devolución parcial';
  if(p['paid']==true)return 'Pago registrado';
  if(p['mode']=='test' && p['attemptState']=='paid')return 'Prueba, sin cargo real';
  if(p['groupActive']==true || ['processing','unknown','challenge'].contains(p['attemptState']))return 'Pago conjunto / en verificación';
  return 'Sin pago confirmado';
}

class GroupReceiptScreen extends ConsumerStatefulWidget {
  const GroupReceiptScreen({
    required this.appointmentId,
    this.admin = false,
    super.key,
  });

  final String appointmentId;
  final bool admin;

  @override
  ConsumerState<GroupReceiptScreen> createState() => _GroupReceiptScreenState();
}

class _GroupReceiptScreenState extends ConsumerState<GroupReceiptScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  late Future<Map<String, dynamic>?> _future;
  bool _busy = false;
  String? _message;
  final _client = http.Client();
  Uri? _checkoutUri;

  @override
  void dispose() {
    _client.close();
    super.dispose();
  }

  Future<Map<String, dynamic>> _api(String action, {bool post = false}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (!oceanGroupOnline || widget.admin || user == null || user.uid != _uid) {
      throw StateError('El pago conjunto no está disponible para esta cuenta.');
    }
    final token = await user.getIdToken();
    if (!_identity || token == null || token.isEmpty) throw StateError('La sesión cambió.');
    final uri = ApiConfig.sessionUri.resolve('/payments/groups/${widget.appointmentId}/$action');
    final headers = {'Authorization':'Bearer $token','Content-Type':'application/json'};
    final response = await (post
      ? _client.post(uri,headers:headers,body:jsonEncode(<String,dynamic>{}))
      : _client.get(uri,headers:headers)).timeout(ApiConfig.timeout);
    if (!_identity) throw StateError('La sesión cambió.');
    final data = jsonDecode(response.body);
    if (response.statusCode<200 || response.statusCode>=300 || data is! Map) {
      throw StateError(data is Map && data['message'] is String
        ? data['message'] as String : 'No pudimos confirmar el pago conjunto.');
    }
    return Map<String,dynamic>.from(data);
  }

  Future<void> _prepareOnline() async {
    if (_busy || !_identity || !oceanGroupOnline || widget.admin) return;
    setState(() { _busy=true; _message=null; _checkoutUri=null; });
    try {
      final data=await _api('checkout',post:true);
      final uri=Uri.parse(data['url'] as String);
      final base=ApiConfig.sessionUri;
      if (uri.scheme!='https' || uri.host!=base.host || uri.port!=base.port ||
          uri.path!='/payments/checkout' || uri.userInfo.isNotEmpty || uri.fragment.isEmpty) {
        throw StateError('Dirección de pago no válida.');
      }
      if (!mounted || !_identity) return;
      if(kIsWeb) {
        setState(()=>_checkoutUri=uri);
      } else {
        if(!await launchUrl(uri,mode:LaunchMode.externalApplication)) throw StateError('No se pudo abrir el pago.');
        if(mounted && _identity) _reload();
      }
    } catch (e) {
      if(mounted && _identity) {
        setState(()=>_message=e is StateError ? e.message.toString()
          : 'No pudimos confirmar el intento. Actualiza el resumen antes de reintentar.');
      }
    } finally {
      if(mounted && _identity)setState(()=>_busy=false);
    }
  }

  Future<void> _launchOnline() async {
    final uri=_checkoutUri;
    if(uri==null || !_identity || _busy || !oceanGroupOnline) return;
    try {
      final ok=await launchUrl(uri,mode:LaunchMode.platformDefault,webOnlyWindowName:'_blank');
      if(!ok && mounted)setState(()=>_message='No se pudo abrir la pestaña. Revisa el bloqueador de ventanas.');
      if(ok && mounted && _identity)setState(()=>_checkoutUri=null);
    } catch (_) {
      if(mounted && _identity)setState(()=>_message='No se pudo abrir el navegador.');
    }
  }

  Future<void> _abandon() async {
    if(_busy || !_identity || !oceanGroupOnline || widget.admin) return;
    final accepted=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Retirar intento sin cargo'),
      content:const Text('Solo se libera un intento que todavía no envió ningún medio de pago. No cancela las citas ni devuelve dinero.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Volver')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Retirar intento'))]));
    if(!mounted || !_identity || accepted!=true || _busy) return;
    setState((){_busy=true;_message=null;_checkoutUri=null;});
    try {
      await _api('abandon',post:true);
      if(mounted && _identity)setState(()=>_message='Intento sin cargo retirado. Puedes elegir otra forma de pago.');
    } catch (e) {
      if(mounted && _identity) {
        setState(()=>_message=e is StateError ? e.message.toString()
          : 'No se pudo retirar el intento. Consulta primero el resultado.');
      }
    } finally {
      if(mounted && _identity){setState(()=>_busy=false);_reload();}
    }
  }

  bool get _identity =>
      _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>?> _load() async {
    if (!oceanGroupReceipts || !_identity) return null;
    await ref.read(apiSessionProvider.future);
    if (!mounted || !_identity) throw StateError('La sesión cambió');
    final result = await Supabase.instance.client.rpc(
      'ocean_group_summary',
      params: {'p_appointment': widget.appointmentId},
    ).timeout(const Duration(seconds: 25));
    if (!mounted || !_identity) throw StateError('La sesión cambió');
    if (result == null) return null;
    final summary = Map<String,dynamic>.from(result as Map);
    if (oceanGroupOnline) {
      try {
        Future<dynamic> online()=>Supabase.instance.client.rpc('ocean_group_online_status',
          params:{'p_appointment':widget.appointmentId}).timeout(const Duration(seconds:20));
        var value=await online();
        if(!mounted || !_identity)throw StateError('La sesión cambió.');
        if(!widget.admin && value is Map &&
            ['processing','unknown','challenge','paid'].contains(value['state'])) {
          // GET synchronizes a verified provider charge. Never creates or re-sends it.
          try {await _api('status');} catch (_) {}
          if(!mounted || !_identity)throw StateError('La sesión cambió.');
          value=await online();
          final refreshed=await Supabase.instance.client.rpc('ocean_group_summary',
            params:{'p_appointment':widget.appointmentId}).timeout(const Duration(seconds:25));
          if(!mounted || !_identity)throw StateError('La sesión cambió.');
          if(refreshed is Map) {
            summary.clear();
            summary.addAll(Map<String,dynamic>.from(refreshed));
          }
        }
        if(!mounted || !_identity)throw StateError('La sesión cambió.');
        summary['online']=value is Map ? Map<String,dynamic>.from(value) : {'error':true};
      } catch (_) {
        if(!mounted || !_identity)throw StateError('La sesión cambió.');
        summary['online']={'error':true};
      }
    }
    return summary;
  }

  void _reload() {
    if (mounted && _identity) setState(() { _checkoutUri=null; _future = _load(); });
  }

  Future<void> _record(Map<String, dynamic> summary) async {
    final amount = summary['total'];
    if (!widget.admin || !_identity || _busy ||
        summary['can_record_local'] != true || (summary['online'] as Map?)?['blocks_local']==true || amount is! num || amount <= 0) {
      return;
    }
    final accepted = await showDialog<bool>(context:context,builder:(context)=>
      AlertDialog(
        title:const Text('Registrar pago de toda la visita'),
        content:Text('Confirma solo si el spa ya recibió ${_money(amount)} por todos estos servicios. Se registrará un recibo y su distribución por cita; no se cargará ninguna tarjeta.'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Volver')),
          FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Sí, ya se recibió')),
        ],
      ));
    if(!mounted || !_identity || accepted!=true || _busy)return;
    setState((){_busy=true;_message=null;});
    try {
      await ref.read(apiSessionProvider.future);
      if(!mounted || !_identity) return;
      final result=await Supabase.instance.client.rpc(
        'ocean_group_record_local',params:{
          'p_appointment':widget.appointmentId,
          'p_expected':amount.toInt(),
        }).timeout(const Duration(seconds:35));
      if(result is! String || result.isEmpty) throw const FormatException('Respuesta incompleta');
      if(mounted && _identity)setState(()=>_message='Pago conjunto registrado. Recibo interno: $result');
    } catch(e) {
      if(mounted && _identity) {
        setState(()=>_message=e is PostgrestException && e.code=='22023'
          ? e.message : 'No pudimos confirmar el resultado. Actualiza el recibo antes de registrar otro pago.');
      }
    } finally {
      if(mounted && _identity){
        setState(()=>_busy=false);
        _reload();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title:const Text('Resumen de la visita'),
      actions:[IconButton(tooltip:'Actualizar',onPressed:_busy?null:_reload,icon:const Icon(Icons.refresh))]),
    body: SafeArea(child:FutureBuilder<Map<String,dynamic>?>(
      future:_future,builder:(context,snapshot){
        if(!_identity)return const Center(child:Text('La sesión cambió.'));
        if(snapshot.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
        if(snapshot.hasError) {
          return Center(child:TextButton(onPressed:_busy?null:_reload,
            child:const Text('No pudimos consultar la visita. Reintentar')));
        }
        final data=snapshot.data;
        if(data==null) {
          return const Center(child:Padding(padding:EdgeInsets.all(24),
            child:Text('Esta cita no pertenece a una visita agrupada.')));
        }
        final items=(data['appointments'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
        final online=data['online'] is Map ? Map<String,dynamic>.from(data['online'] as Map) : <String,dynamic>{};
        final onlineState=online['state'];
        final eligible=groupCanStartOnline(items,online);
        return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
          child:ListView(padding:const EdgeInsets.all(20),children:[
            Text('${items.length} servicios en una visita',style:Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height:8),
            const Text('Importes registrados por el servidor. Las cancelaciones o pagos parciales se revisan por cita.'),
            const SizedBox(height:16),
            for(final item in items)Card(child:ListTile(
              title:Text(item['service'] as String? ?? 'Servicio'),
              subtitle:Text('${_status(item['status'] as String? ?? '')} · ${_linePayment(item['payment'])}'),
              trailing:Text(_money(item['total'])),
            )),
            const Divider(height:28),
            Text('Importe original: ${_money(data['subtotal'])}'),
            Text('Descuentos: ${_money(data['discount'])}'),
            Text('Total de los servicios: ${_money(data['total'])}',style:Theme.of(context).textTheme.titleLarge),
            const SizedBox(height:12),
            if(data['receipt_id']!=null) ...[
              Text('Recibo interno: ${data['receipt_id']}'),
              Text('Dinero registrado en local: ${_money(data['received_cents'])}'),
              const Text('El recibo interno no sustituye un comprobante tributario.'),
            ] else if(widget.admin && data['can_record_local']==true && online['blocks_local']!=true)
              FilledButton.icon(onPressed:_busy?null:()=>_record(data),icon:const Icon(Icons.receipt_long_outlined),
                label:const Text('Registrar un pago de toda la visita')),
            if(oceanGroupOnline) ...[
              const Divider(height:28),
              Text('Pago online de la visita',style:Theme.of(context).textTheme.titleLarge),
              const SizedBox(height:6),
              if(online['error']==true)
                const Text('El estado del pago conjunto no está confirmado. Actualiza antes de intentar un cobro.')
              else ...[
                Text(groupOnlineLabel(online)),
                if(online['disputed']==true) const Text('Pago en disputa · requiere revisión del spa.'),
                if(online['refunded'] is num && (online['refunded'] as num)>0)
                  Text('Devolución acumulada: ${_money(online['refunded'])}'),
                if(!widget.admin && online['can_start']==true && eligible)
                  FilledButton.icon(onPressed:_busy?null:(_checkoutUri!=null?_launchOnline:_prepareOnline),
                    icon:const Icon(Icons.open_in_new),
                    label:Text(_checkoutUri!=null?'Abrir checkout en otra pestaña':onlineState=='ready'?'Continuar intento preparado':'Pagar toda la visita online')),
                if(!widget.admin && _checkoutUri!=null)
                  const Text('Al terminar, vuelve aquí y actualiza el resumen. Abrir la página no confirma un cobro.'),
                if(!widget.admin && online['can_abandon']==true)
                  OutlinedButton(onPressed:_busy?null:_abandon,child:const Text('Retirar intento sin cargo')),
              ],
            ] else if(data['receipt_id']==null && !(widget.admin && data['can_record_local']==true))
              const Text('Consulta los estados individuales. El pago online conjunto aún no está habilitado.'),
            if(_busy)const LinearProgressIndicator(),
            if(_message!=null)Padding(padding:const EdgeInsets.all(12),child:Text(_message!)),
          ])));
      },
    )),
  );
}

