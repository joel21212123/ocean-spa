import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../data/admin_catalog.dart';
import 'agenda_dashboard.dart';
import 'agenda_dashboard_model.dart';

const oceanOperatorRoles = bool.fromEnvironment('OCEAN_OPERATOR_ROLES');
const oceanAdminDailyAgenda = oceanOperatorRoles &&
    bool.fromEnvironment('OCEAN_ADMIN_DAILY_AGENDA');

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
        subtitle:const Text('Dashboard · agenda, búsqueda y disponibilidad'),
        trailing:const Icon(Icons.chevron_right),
        onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const OperatorAgendaScreen()))));
  }
}

class OperatorAgendaScreen extends ConsumerStatefulWidget{
  const OperatorAgendaScreen({this.admin = false, super.key});
  final bool admin;
  @override ConsumerState<OperatorAgendaScreen> createState()=>_OperatorAgendaState();
}
class _OperatorAgendaState extends ConsumerState<OperatorAgendaScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  DateTime _day = _today();
  Timer? _autoRefresh;
  int _generation = 0;
  bool _busy = false, _loading = true;
  String? _message, _loadError, _loadedRole;
  dynamic _loadedSpecialistId;
  List<AgendaItem>? _items;
  DateTime? _loadedDay, _lastRefresh;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
    _autoRefresh = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted && !_busy && !_loading && ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _refresh();
      }
    });
  }

  @override
  void dispose() {
    _autoRefresh?.cancel();
    super.dispose();
  }

  bool get _identity => _uid != null && FirebaseAuth.instance.currentUser?.uid == _uid;

  bool get _enabled => widget.admin ? oceanAdminDailyAgenda : oceanOperatorRoles;

  void _invalidateAccess() {
    if (widget.admin) {
      ref.invalidate(adminRoleProvider);
    } else {
      ref.invalidate(oceanOperatorProvider);
    }
  }

  Future<void> _refresh({bool clear = false}) async {
    final uid = _uid;
    if (!mounted || !_identity || !_enabled || uid == null) return;
    final ticket = ++_generation;
    final date = _day;
    setState(() {
      _loading = true;
      _loadError = null;
      if (clear) {
        _items = null;
        _loadedRole = null;
        _loadedSpecialistId = null;
        _loadedDay = null;
      }
    });
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted || !_identity || ticket != _generation) return;
      final String role;
      final dynamic specialistId;
      final dynamic rows;
      if (widget.admin) {
        final before = await ref.read(adminRoleProvider.future);
        if (before != 'owner' && before != 'manager') {
          throw StateError('Acceso administrativo restringido.');
        }
        rows = await _rpc('ocean_admin_daily_agenda', uid, {'p_day': _date(date)});
        final after = await ref.read(adminRoleProvider.future);
        if (after != before) throw StateError('El perfil administrativo cambió.');
        role = before!;
        specialistId = null;
      } else {
        final before = await _rpc('ocean_operator_me', uid);
        final currentRole = before is Map ? before['role'] : null;
        if (currentRole != 'reception' && currentRole != 'specialist') {
          throw StateError('Perfil operativo no disponible.');
        }
        rows = await _rpc('ocean_operator_agenda', uid, {'p_day': _date(date)});
        final after = await _rpc('ocean_operator_me', uid);
        if (after is! Map || after['role'] != currentRole ||
            after['specialist_id'] != before['specialist_id']) {
          throw StateError('El perfil operativo cambió.');
        }
        role = currentRole as String;
        specialistId = after['specialist_id'];
      }
      if (!mounted || !_identity || ticket != _generation) return;
      setState(() {
        _items = (rows as List).map((row) => AgendaItem.operator(Map<String, dynamic>.from(row as Map))).toList();
        _loadedRole = role;
        _loadedSpecialistId = specialistId;
        _loadedDay = date;
        _lastRefresh = DateTime.now();
      });
    } catch (e) {
      if (mounted && ticket == _generation) {
        setState(() {
          _items = null;
          _loadedRole = null;
          _loadError = _error(e);
        });
      }
    } finally {
      if (mounted && ticket == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _pause(int minutes) async {
    if (widget.admin || _busy || !_identity || ref.read(oceanOperatorProvider).asData?.value?['role'] != 'specialist') return;
    setState(() { _busy = true; _message = null; });
    try {
      await ref.read(apiSessionProvider.future);
      if (!mounted || !_identity) return;
      await _rpc('ocean_operator_pause', _uid!, {'p_minutes': minutes});
      if (mounted && _identity) {
        setState(() => _message = minutes == 0
            ? 'Pausa propia retirada. El horario sigue sujeto a turnos y bloqueos del spa.'
            : 'Pausa guardada por $minutes minutos.');
      }
    } catch (e) {
      if (mounted) setState(() => _message = _error(e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(oceanOperatorProvider);
        _refresh();
      }
    }
  }

  void _selectDay(DateTime day) {
    final today = _today();
    if (day.isBefore(today.subtract(const Duration(days: 31))) ||
        day.isAfter(today.add(const Duration(days: 90))) || day == _day) {
      return;
    }
    _day = day;
    _refresh(clear: true);
  }

  Future<void> _pick() async {
    final today = _today();
    final first = today.subtract(const Duration(days: 31));
    final last = today.add(const Duration(days: 90));
    final initial = _day.isBefore(first) ? first : _day.isAfter(last) ? last : _day;
    final d = await showDatePicker(context: context, initialDate: initial,
      firstDate: first, lastDate: last);
    if (mounted && d != null) _selectDay(d);
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.admin ? null : ref.watch(oceanOperatorProvider);
    final adminProfile = widget.admin ? ref.watch(adminRoleProvider) : null;
    final r = profile?.asData?.value;
    final role = widget.admin ? adminProfile?.asData?.value : r?['role'];
    final specialist = !widget.admin && role == 'specialist';
    final allowed = widget.admin ? role == 'owner' || role == 'manager'
        : role == 'reception' || role == 'specialist';
    final checking = widget.admin ? adminProfile?.isLoading == true : profile?.isLoading == true;
    final today = _today();
    final validRows = _items != null && _loadedRole == role && _loadedSpecialistId == r?['specialist_id'] && _loadedDay == _day;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.admin ? 'Ocean · Agenda administrativa' : r == null ? 'Mi panel' : specialist ? 'Mi agenda' : 'Ocean · Recepción'),
        actions: [IconButton(tooltip: 'Actualizar agenda',
          onPressed: _busy || _loading || !allowed ? null : () {
            _invalidateAccess();
            _refresh();
          }, icon: const Icon(Icons.refresh))],
      ),
      body: !_enabled || !_identity
          ? const Center(child: Text('Acceso restringido.'))
          : checking && !allowed
          ? const Center(child: CircularProgressIndicator())
          : !allowed
          ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(widget.admin ? 'Acceso administrativo no disponible.' : 'Perfil operativo no disponible.'),
            TextButton(onPressed: () {
              _invalidateAccess();
              _refresh(clear: true);
            }, child: const Text('Revisar acceso')),
          ]))
          : SafeArea(child: Align(alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: specialist ? 1000 : 1320),
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    Text(widget.admin ? 'Agenda diaria del negocio' : specialist ? 'Tu jornada · ${r?['specialist_name'] ?? ''}' : 'Central de reservas',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                    Text(widget.admin ? 'Todas las citas del día seleccionado. Gestiona las modificaciones desde Reservas y pagos.' : specialist ? 'Tus citas y pausas personales.' : 'Planifica y consulta la agenda del equipo. Acceso de recepción, sin cobros ni edición.',
                      style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    if (specialist) Card(child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r?['pause_until'] == null ? 'Sin pausa personal activa' : 'Pausa hasta las ${_hour(r?['pause_until'])}',
                          style: Theme.of(context).textTheme.titleMedium),
                        const Text('No cancela citas existentes.'),
                        const SizedBox(height: 8),
                        Wrap(spacing: 8, runSpacing: 8, children: [
                          for (final mins in [30,60,120])
                            OutlinedButton(onPressed: _busy ? null : () => _pause(mins), child: Text('Pausa $mins min')),
                          TextButton(onPressed: _busy ? null : () => _pause(0), child: const Text('Retirar mi pausa')),
                        ]),
                      ]),
                    )),
                    if (_message != null) Semantics(liveRegion: true, child: Text(_message!)),
                    if (_busy || _loading) const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      IconButton(tooltip: 'Día anterior',
                        onPressed: !_day.isAfter(today.subtract(const Duration(days: 31))) ? null : () => _selectDay(_day.subtract(const Duration(days: 1))),
                        icon: const Icon(Icons.chevron_left)),
                      OutlinedButton.icon(onPressed: _pick, icon: const Icon(Icons.calendar_today_outlined), label: Text(agendaDateLabel(_day))),
                      IconButton(tooltip: 'Día siguiente',
                        onPressed: !_day.isBefore(today.add(const Duration(days: 90))) ? null : () => _selectDay(_day.add(const Duration(days: 1))),
                        icon: const Icon(Icons.chevron_right)),
                      TextButton(onPressed: _day == today ? null : () => _selectDay(today), child: const Text('Hoy')),
                      TextButton(onPressed: _day == today.add(const Duration(days: 1)) ? null : () => _selectDay(today.add(const Duration(days: 1))), child: const Text('Mañana')),
                    ]),
                    if (validRows && _lastRefresh != null)
                      Text('Última actualización: ${limaTime(_lastRefresh)} · actualización automática mientras el panel esté abierto.',
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 10),
                    if (_loadError != null)
                      Card(child: Padding(padding: const EdgeInsets.all(20),
                        child: Column(children: [
                          const Icon(Icons.cloud_off_outlined),
                          Text(_loadError!, textAlign: TextAlign.center),
                          TextButton(onPressed: () => _refresh(clear: true), child: const Text('Reintentar consulta')),
                        ])))
                    else if (validRows)
                      AgendaDashboard(
                        key: ValueKey('$role-${_date(_day)}'),
                        items: _items!,
                        scope: 'Resumen del día seleccionado · horario de Perú',
                        showFinancial: !specialist,
                      )
                    else const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
                  ],
                ),
              ),
            ),
          )),
    );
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
    final rows=await _rpc('ocean_operator_list',_uid);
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
      await _rpc('ocean_operator_assign',_uid,{'p_uid':uid.trim(),'p_role':role,'p_specialist':specialist,'p_active':active});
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
