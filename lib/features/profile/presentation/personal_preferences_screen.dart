import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../auth/presentation/controllers/ctrl_api_session.dart';
import '../data/customer_profile.dart';

/// Enabled only after the isolated SQL has been checked on Ocean.
const oceanProfilePreferences = bool.fromEnvironment('OCEAN_PROFILE_PREFERENCES');

class PersonalPreferencesScreen extends ConsumerStatefulWidget {
  const PersonalPreferencesScreen({super.key});
  @override
  ConsumerState<PersonalPreferencesScreen> createState() => _PersonalPreferencesState();
}
class _PersonalPreferencesState extends ConsumerState<PersonalPreferencesScreen> {
  final _uid = FirebaseAuth.instance.currentUser?.uid;
  final _alias = TextEditingController();
  final _customGender = TextEditingController();
  static const _genderChoices = ['Mujer', 'Hombre', 'No binario', 'Otra identidad', 'Prefiero no decirlo'];
  String? _gender;
  DateTime? _birthday;
  bool _promotions = false;
  bool _birthdayOffers = false;
  bool _busy = true, _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }
  @override
  void dispose() {
    _alias.dispose();
    _customGender.dispose();
    super.dispose();
  }
  Future<void> _load() async {
    setState(() { _busy = true; _error = null; });
    try {
      if (_uid == null) throw const ProfileException('Vuelve a iniciar sesión.');
      await ref.read(apiSessionProvider.future);
      CustomerProfiles.checkIdentity(_uid!);
      final row = await Supabase.instance.client.from('ocean_profile_preferences')
          .select('alias, gender, birth_date, promotions_opt_in, birthday_offers')
          .eq('user_id', _uid!).maybeSingle().timeout(const Duration(seconds:20));
      CustomerProfiles.checkIdentity(_uid!);
      if (!mounted) return;
      final gender = row?['gender'] as String?;
      _alias.text = row?['alias'] as String? ?? '';
      _gender = gender == null ? null : _genderChoices.contains(gender) ? gender : 'Otra identidad';
      _customGender.text = gender != null && !_genderChoices.contains(gender) ? gender : '';
      _birthday = DateTime.tryParse(row?['birth_date'] as String? ?? '');
      _promotions = row?['promotions_opt_in'] == true;
      _birthdayOffers = row?['birthday_offers'] == true && _birthday != null && _promotions;
      _loaded = true;
    } catch (_) {
      if (mounted) _error = 'No pudimos cargar tus preferencias. Reintenta; no se modificará tu cuenta.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  String? _textOrNull(String value) => value.trim().isEmpty ? null : value.trim();
  String? get _date => _birthday == null ? null :
    '${_birthday!.year.toString().padLeft(4,'0')}-${_birthday!.month.toString().padLeft(2,'0')}-${_birthday!.day.toString().padLeft(2,'0')}';
  Future<void> _save() async {
    if (_busy || !_loaded || _uid == null) return;
    setState(() { _busy = true; _error = null; });
    try {
      await ref.read(apiSessionProvider.future);
      CustomerProfiles.checkIdentity(_uid!);
      final gender = _gender == 'Otra identidad' ? _textOrNull(_customGender.text) ?? 'Otra identidad' : _gender;
      await Supabase.instance.client.from('ocean_profile_preferences').upsert({
        'user_id': _uid!, 'alias': _textOrNull(_alias.text),
        'gender': gender, 'birth_date': _date,
        'promotions_opt_in': _promotions,
        'birthday_offers': _promotions && _birthday != null && _birthdayOffers,
      }, onConflict:'user_id').timeout(const Duration(seconds:20));
      CustomerProfiles.checkIdentity(_uid!);
      if (!mounted) return;
      Navigator.pop(context,true);
    } catch (_) {
      if (mounted) _error = 'No pudimos guardar. Comprueba tu sesión y reintenta.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_busy, child: Scaffold(
    appBar: AppBar(title: const Text('Preferencias personales')),
    body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),
      child: ListView(padding: const EdgeInsets.all(24), children: [
        const Text('Personaliza tu experiencia', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        const Text('Todos estos datos son opcionales. El correo sigue siendo el acceso a tu cuenta. Tus datos no determinan si puedes reservar.'),
        const SizedBox(height: 20),
        if (_busy) const LinearProgressIndicator(),
        if (_error != null) Text(_error!),
        if (!_loaded && !_busy) OutlinedButton(onPressed:_load,child: const Text('Reintentar')),
        if (_loaded) ...[
          TextField(controller:_alias,enabled:!_busy,maxLength:60,decoration: const InputDecoration(labelText:'Alias visible para ti (opcional)')),
          const SizedBox(height: 12),
          const Text('Género o identidad (opcional)'),
          Wrap(spacing:8,runSpacing:8,children:[
            for(final choice in _genderChoices)
              ChoiceChip(label:Text(choice),selected:_gender==choice,
                onSelected:_busy?null:(selected)=>setState(()=>_gender=selected?choice:null)),
            TextButton(onPressed:_busy?null:()=>setState((){_gender=null;_customGender.clear();}),child:const Text('No guardar dato')),
          ]),
          if(_gender=='Otra identidad') TextField(controller:_customGender,enabled:!_busy,maxLength:80,
            decoration:const InputDecoration(labelText:'Descríbelo si quieres')),
          const SizedBox(height: 16),
          OutlinedButton.icon(onPressed:_busy?null:()async {
            final now=DateTime.now();
            final date=await showDatePicker(context:context,firstDate:DateTime(now.year-120),lastDate:now,
              initialDate:_birthday??DateTime(now.year-18,now.month,now.day));
            if(mounted&&date!=null)setState(()=>_birthday=date);
          },icon:const Icon(Icons.cake_outlined),label:Text(_date??'Fecha de cumpleaños (opcional)')),
          if(_birthday!=null) TextButton(onPressed:_busy?null:()=>setState((){_birthday=null;_birthdayOffers=false;}),child:const Text('Eliminar fecha')),
          const SizedBox(height:12),
          SwitchListTile.adaptive(value:_promotions,title:const Text('Quiero recibir promociones'),
            subtitle:const Text('Preferencia voluntaria; el envío automático se habilitará cuando el servidor de avisos esté configurado.'),
            onChanged:_busy?null:(v)=>setState((){_promotions=v;if(!v)_birthdayOffers=false;})),
          SwitchListTile.adaptive(value:_birthdayOffers,title:const Text('Ofertas de cumpleaños'),
            onChanged:_busy||!_promotions||_birthday==null?null:(v)=>setState(()=>_birthdayOffers=v)),
          const SizedBox(height: 16),
          FilledButton(onPressed:_busy?null:_save,child: const Text('Guardar preferencias')),
        ],
      ])))),
  ));
}
