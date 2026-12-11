import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const oceanRemotePush = bool.fromEnvironment('OCEAN_REMOTE_PUSH') &&
    bool.fromEnvironment('OCEAN_NOTIFICATION_CENTER') &&
    bool.fromEnvironment('OCEAN_PROFILE_PREFERENCES') &&
    !bool.fromEnvironment('OCEAN_DEMO');

class PushDevicePreferences {
  const PushDevicePreferences({this.appointments=false,this.promotions=false});
  final bool appointments,promotions;
  bool get active => appointments || promotions;
}

/// Registration is opt-in. No FID or credentials are logged. The database
/// remains the authority for consent and the current account.
class OceanPushDevice {
  static const _uidKey='ocean_push_uid';
  static const _fidKey='ocean_push_fid';
  static const _appointmentKey='ocean_push_appointments';
  static const _promotionKey='ocean_push_promotions';
  static const _revokeKey='ocean_push_pending_revoke';
  static StreamSubscription<String>? _rotation;
  static Future<void> _tail=Future<void>.value();

  static bool get supported => oceanRemotePush && !kIsWeb &&
      (defaultTargetPlatform==TargetPlatform.android || defaultTargetPlatform==TargetPlatform.iOS);

  static bool _same(String uid)=>FirebaseAuth.instance.currentUser?.uid==uid;

  static Future<T> _serialize<T>(Future<T> Function() work) {
    final next=_tail.then((_)=>work());
    _tail=next.then<void>((_) {}, onError:(Object _,StackTrace __){});
    return next;
  }

  static PushDevicePreferences _local(SharedPreferences prefs,String uid) {
    if(prefs.getString(_uidKey)!=uid || prefs.getBool(_revokeKey)==true) return const PushDevicePreferences();
    return PushDevicePreferences(appointments:prefs.getBool(_appointmentKey)==true,
      promotions:prefs.getBool(_promotionKey)==true);
  }

  static Future<PushDevicePreferences> preferences() async {
    if(!supported)return const PushDevicePreferences();
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid==null)return const PushDevicePreferences();
    final prefs=await SharedPreferences.getInstance();
    final local=_local(prefs,uid);
    final fid=prefs.getString(_fidKey);
    if(!local.active || fid==null)return const PushDevicePreferences();
    if(!_same(uid))return const PushDevicePreferences();
    final result=await Supabase.instance.client.rpc('ocean_push_preferences',params:{'p_installation':fid})
      .timeout(const Duration(seconds:12));
    if(!_same(uid))return const PushDevicePreferences();
    if(result is! Map || result['active']!=true)return const PushDevicePreferences();
    return PushDevicePreferences(appointments:result['appointment_alerts']==true,
      promotions:result['promotion_alerts']==true);
  }

  static Future<void> _clear(SharedPreferences prefs) async {
    for(final key in [_uidKey,_fidKey,_appointmentKey,_promotionKey,_revokeKey]){
      await prefs.remove(key);
    }
  }

  static Future<void> _save(SharedPreferences prefs,String uid,String fid,PushDevicePreferences value)async{
    await prefs.setString(_uidKey,uid);
    await prefs.setString(_fidKey,fid);
    await prefs.setBool(_appointmentKey,value.appointments);
    await prefs.setBool(_promotionKey,value.promotions);
    await prefs.setBool(_revokeKey,false);
  }

  static Future<void> _registerServer(String uid,String fid,PushDevicePreferences value,SharedPreferences prefs) async {
    if(!_same(uid) || !RegExp(r'^[A-Za-z0-9_-]{16,128}$').hasMatch(fid))throw StateError('La sesión o el identificador cambió.');
    final old=prefs.getString(_fidKey);
    if(old!=null && old!=fid && prefs.getString(_uidKey)==uid) {
      // Disable the old FID before switching so a rotation cannot create two deliveries.
      await Supabase.instance.client.rpc('ocean_push_unregister',params:{'p_installation':old}).timeout(const Duration(seconds:12));
    }
    if(!_same(uid))throw StateError('La sesión cambió.');
    final result=await Supabase.instance.client.rpc('ocean_push_register',params:{
      'p_installation':fid,'p_platform':defaultTargetPlatform==TargetPlatform.iOS?'ios':'android',
      'p_appointments':value.appointments,'p_promotions':value.promotions,
    }).timeout(const Duration(seconds:15));
    if(!_same(uid) || result is! Map || result['active']!=true)throw StateError('No se confirmó el consentimiento.');
    await _save(prefs,uid,fid,value);
  }

  static Future<String> _fid(FirebaseMessaging messaging)async{
    final done=Completer<String>();
    final sub=messaging.onRegistered.listen((fid){
      if(!done.isCompleted)done.complete(fid);
    },onError:(Object error,StackTrace stack){
      if(!done.isCompleted)done.completeError(error,stack);
    });
    // Listen before register, as the current FID API emits asynchronously.
    try{
      // Attach handlers to registration and the event immediately; neither
      // timeout can become an unhandled asynchronous error.
      final result=await Future.wait<Object?>([
        messaging.register().timeout(const Duration(seconds:20)).then<Object?>((_)=>null),
        done.future.timeout(const Duration(seconds:20)),
      ],eagerError:true);
      return result[1] as String;
    }finally{await sub.cancel();}
  }

  static Future<void> _activate(String uid,PushDevicePreferences value,{required bool ask}) async {
    if(!supported || !_same(uid) || !value.active)throw StateError('Avisos remotos no disponibles.');
    final messaging=FirebaseMessaging.instance;
    final settings=ask?await messaging.requestPermission(alert:true,badge:true,sound:true)
      :await messaging.getNotificationSettings();
    if(settings.authorizationStatus!=AuthorizationStatus.authorized &&
       settings.authorizationStatus!=AuthorizationStatus.provisional) {
      throw StateError('Permite notificaciones en los ajustes del dispositivo.');
    }
    if(defaultTargetPlatform==TargetPlatform.iOS && await messaging.getAPNSToken()==null) {
      throw StateError('Apple aún no confirmó los permisos APNs. Vuelve a probar en un dispositivo firmado.');
    }
    if(!_same(uid))throw StateError('La sesión cambió.');
    await _rotation?.cancel();
    _rotation=null;
    final prefs=await SharedPreferences.getInstance();
    final hadLocal=_local(prefs,uid).active;
    try{
      final fid=await _fid(messaging);
      await _registerServer(uid,fid,value,prefs);
      _rotation=messaging.onRegistered.listen((newFid){
        unawaited(_serialize<void>(()async{
          if(!_same(uid))return;
          final current=await SharedPreferences.getInstance();
          if(!_same(uid))return;
          final consent=_local(current,uid);
          if(consent.active)await _registerServer(uid,newFid,consent,current);
        }).catchError((_){}));
      });
    }catch(_){
      if(!hadLocal) {
        try{await messaging.unregister().timeout(const Duration(seconds:8));}catch(_){}
      }
      rethrow;
    }
  }

  static Future<void> activate(PushDevicePreferences value) => _serialize(()async{
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid==null)throw StateError('Inicia sesión.');
    await _activate(uid,value,ask:true);
  });

  static Future<bool> _revoke(SharedPreferences prefs,String? uid) async {
    await _rotation?.cancel();
    _rotation=null;
    final fid=prefs.getString(_fidKey);
    final stored=prefs.getString(_uidKey);
    if(fid==null){await _clear(prefs);return true;}
    await prefs.setBool(_revokeKey,true);
    bool server=false,provider=false;
    if(uid!=null && stored==uid && _same(uid)){
      try{
        await Supabase.instance.client.rpc('ocean_push_unregister',params:{'p_installation':fid}).timeout(const Duration(seconds:8));
        server=true;
      }catch(_){}
    }
    try{
      await FirebaseMessaging.instance.unregister().timeout(const Duration(seconds:8));
      provider=true;
    }catch(_){}
    if(server || provider)await _clear(prefs);
    return server || provider;
  }

  static Future<bool> localAppointmentAlerts() async {
    if(!supported)return false;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid==null)return false;
    final prefs=await SharedPreferences.getInstance();
    return _same(uid)&&_local(prefs,uid).appointments;
  }

  static Future<bool> disable() => _serialize(()async{
    if(!supported)return true;
    return _revoke(await SharedPreferences.getInstance(),FirebaseAuth.instance.currentUser?.uid);
  });

  /// Called after authenticated API session restoration; never asks permission.
  static Future<void> restore() => _serialize(()async{
    if(!supported)return;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid==null)return;
    final prefs=await SharedPreferences.getInstance();
    final stored=prefs.getString(_uidKey);
    if(prefs.getBool(_revokeKey)==true || (stored!=null && stored!=uid)){
      await _revoke(prefs,uid);
      return;
    }
    final value=_local(prefs,uid);
    if(!value.active)return;
    final permission=await FirebaseMessaging.instance.getNotificationSettings();
    if(permission.authorizationStatus!=AuthorizationStatus.authorized &&
       permission.authorizationStatus!=AuthorizationStatus.provisional){
      await _revoke(prefs,uid);return;
    }
    // Fetch server-side preferences before any refresh so a remote revocation
    // or global marketing opt-out cannot be silently re-enabled.
    final confirmed=await preferences();
    if(!confirmed.active){await _revoke(prefs,uid);return;}
    if(_same(uid))await _activate(uid,confirmed,ask:false);
  });

  /// Best effort at sign-out. If offline, keep the pending revocation marker
  /// and retry on next restoration; the push payload never has personal data.
  static Future<void> beforeSignOut()async{
    if(!supported)return;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid==null)return;
    try{
      await _serialize<void>(()async{
        if(!_same(uid))return;
        await _revoke(await SharedPreferences.getInstance(),uid);
      }).timeout(const Duration(seconds:20));
    }catch(_){}
  }
}
