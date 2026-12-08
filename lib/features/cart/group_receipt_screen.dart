import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/presentation/controllers/ctrl_api_session.dart';

const oceanGroupReceipts = bool.fromEnvironment('OCEAN_GROUP_BOOKING') &&
    bool.fromEnvironment('OCEAN_GROUP_RECEIPTS');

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
    return result == null ? null : Map<String, dynamic>.from(result as Map);
  }

  void _reload() {
    if (mounted && _identity) setState(() => _future = _load());
  }

  Future<void> _record(Map<String, dynamic> summary) async {
    final amount = summary['total'];
    if (!widget.admin || !_identity || _busy ||
        summary['can_record_local'] != true || amount is! num || amount <= 0) {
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
      if(mounted && _identity)setState(()=>_message=e is PostgrestException && e.code=='22023'
        ? e.message : 'No pudimos confirmar el resultado. Actualiza el recibo antes de registrar otro pago.');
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
        if(snapshot.hasError)return Center(child:TextButton(onPressed:_busy?null:_reload,
          child:const Text('No pudimos consultar la visita. Reintentar')));
        final data=snapshot.data;
        if(data==null)return const Center(child:Padding(padding:EdgeInsets.all(24),
          child:Text('Esta cita no pertenece a una visita agrupada.')));
        final items=(data['appointments'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
        return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:760),
          child:ListView(padding:const EdgeInsets.all(20),children:[
            Text('${items.length} servicios en una visita',style:Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height:8),
            const Text('Importes registrados por el servidor. Las cancelaciones o pagos parciales se revisan por cita.'),
            const SizedBox(height:16),
            for(final item in items)Card(child:ListTile(
              title:Text(item['service'] as String? ?? 'Servicio'),
              subtitle:Text('${_status(item['status'] as String? ?? '')} · ${(item['payment'] as Map?)?['paid']==true?'Pago registrado':'Sin pago confirmado'}'),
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
            ] else if(widget.admin && data['can_record_local']==true)
              FilledButton.icon(onPressed:_busy?null:()=>_record(data),icon:const Icon(Icons.receipt_long_outlined),
                label:const Text('Registrar un pago de toda la visita'))
            else const Text('Consulta los estados individuales. El pago online conjunto aún no está habilitado.'),
            if(_busy)const LinearProgressIndicator(),
            if(_message!=null)Padding(padding:const EdgeInsets.all(12),child:Text(_message!)),
          ])));
      },
    )),
  );
}
