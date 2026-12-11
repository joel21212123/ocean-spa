// Pure presentation policy. The server remains responsible for all locks,
// amounts, identities and decisions to actually initiate a provider attempt.
bool groupCanStartOnline(List<Map<String,dynamic>> items, Map<String,dynamic> online) {
  if (online['error']==true || online['can_start']!=true || items.length<2 || items.length>8) {
    return false;
  }
  final state=online['state'];
  if (!['none','ready','failed'].contains(state) && !(state=='paid' && online['mode']=='test')) {
    return false;
  }
  final valid=items.every((r) {
    final pay=r['payment'];
    final total=r['total'];
    final ownReady=online['state']=='ready' && pay is Map && pay['groupActive']==true;
    return r['status']=='confirmed' && total is num && total.isFinite && total>=0 && total==total.round() &&
      pay is Map && pay['paid']!=true && pay['paymentStatus']==null && pay['disputed']!=true &&
      (pay['locked']!=true || ownReady) &&
      (pay['attemptState']==null || pay['attemptState']=='failed' || ownReady);
  });
  if(!valid) return false;
  final total=items.fold<num>(0,(sum,r)=>sum+(r['total'] as num));
  return total>=300 && total<=999900;
}

String groupOnlineLabel(Map<String,dynamic> online) {
  if(online['error']==true) return 'Estado sin confirmar. Actualiza antes de intentar un cobro.';
  return switch(online['state']) {
    'ready'=>'Intento preparado. Aún no se envió un medio de pago.',
    'processing'||'unknown'||'challenge'=>'Pago en verificación. No repitas el cobro ni pagues por separado.',
    'paid'=>online['mode']=='test'?'Prueba completada. No se realizó ningún cobro real.':'Pago conjunto confirmado por Ocean.',
    'failed'=>'El intento anterior fue cerrado. Consulta los estados antes de iniciar otro.',
    _=>'No hay un pago online conjunto iniciado.',
  };
}
