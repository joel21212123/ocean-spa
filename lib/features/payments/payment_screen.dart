import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_config.dart';
import '../../core/widgets/ocean_web_booking.dart';
import '../cart/group_receipt_screen.dart';

// La variante de presentación no puede iniciar pagos electrónicos.
const oceanDemo = bool.fromEnvironment('OCEAN_DEMO', defaultValue: false);

String paymentMoney(dynamic cents) => cents == null
    ? 'Por cotizar'
    : 'S/ ${((cents as num) / 100).toStringAsFixed(2)}';
String paymentLabel(Map<String, dynamic> p) {
  if (p.isEmpty) return 'Estado de pago aún no consultado';
  if (p['disputed'] == true) {
    return 'Pago en revision · Consulta con el spa';
  }
  if (p['paid'] == true) {
    return p['provider'] == 'local' ? 'Pagado en el local' : 'Pagado online';
  }
  if (p['paymentStatus'] == 'refunded') {
    return 'Pago devuelto';
  }
  if (p['paymentStatus'] == 'partially_refunded') {
    return 'Devolucion parcial · Consulta con el spa';
  }
  if (p['mode'] == 'test' && p['attemptState'] == 'paid') {
    return 'Prueba completada · Pago real pendiente';
  }
  if (['processing', 'unknown', 'challenge'].contains(p['attemptState'])) {
    return 'Pago en verificacion · No repitas el cobro';
  }
  return 'Pendiente de pago';
}

class PaymentChoice extends StatefulWidget {
  const PaymentChoice({required this.onSelected, super.key});
  final ValueChanged<bool> onSelected;
  @override
  State<PaymentChoice> createState() => _PaymentChoiceState();
}

class _PaymentChoiceState extends State<PaymentChoice> {
  int _index = 0;

  @override
  Widget build(BuildContext context) => OceanBookingPaymentOptions(
    selectedIndex: oceanDemo ? 0 : _index,
    allowOnline: !oceanDemo,
    onSelected: (index) => setState(() => _index = oceanDemo ? 0 : index),
    onContinue: () => widget.onSelected(!oceanDemo && _index == 1),
  );
}

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({required this.appointmentId, super.key});
  final String appointmentId;
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  final _client = http.Client();
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  Map<String, dynamic>? _summary;
  Map<String, dynamic> _status = {};
  String? _error;
  String? _session;
  Uri? _checkoutUri;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _client.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) {
      _refresh();
    }
  }

  Future<Map<String, dynamic>> _api(
    String path, {
    bool post = false,
    Map<String, dynamic>? body,
  }) async {
    if (oceanDemo && post && path.endsWith('/checkout')) {
      throw StateError('El pago online está desactivado en la demo.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != _uid) {
      throw StateError('Tu sesion cambio. Vuelve a iniciar sesion.');
    }
    final token = await user.getIdToken();
    final uri = ApiConfig.sessionUri.resolve('/payments/$path');
    final headers = {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
    final response =
        await (post
                ? _client.post(
                    uri,
                    headers: headers,
                    body: jsonEncode(body ?? {}),
                  )
                : _client.get(uri, headers: headers))
            .timeout(ApiConfig.timeout);
    if (FirebaseAuth.instance.currentUser?.uid != _uid) {
      throw StateError('Tu sesion cambio.');
    }
    final data = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        data is Map && data['message'] is String
            ? data['message'] as String
            : 'No pudimos consultar el pago.',
      );
    }
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> _refresh() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Una conciliación temporalmente fallida no impide consultar el estado
      // persistido de la reserva. No se reenvía ningún cargo desde aquí.
      String? syncWarning;
      if (_session != null) {
        try {
          await _api('status', post: true, body: {'session': _session});
        } catch (_) {
          syncWarning = 'El proveedor aún no confirma el resultado. No repitas el pago.';
        }
      }
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) return;
      final result = await Supabase.instance.client
          .rpc('ocean_payment_status', params: {'p_id': widget.appointmentId})
          .timeout(const Duration(seconds: 30));
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != _uid) return;
      setState(() {
        _status = Map<String, dynamic>.from(result as Map);
        _error = syncWarning;
      });
      try {
        final summary = await _api('appointments/${widget.appointmentId}');
        if (mounted && FirebaseAuth.instance.currentUser?.uid == _uid) {
          setState(() => _summary = summary);
        }
      } catch (_) {
        if (mounted && FirebaseAuth.instance.currentUser?.uid == _uid) {
          setState(() {
            _summary = null;
            _error = syncWarning ?? 'La cita existe. No pudimos consultar su importe ahora. Actualiza antes de pagar.';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is StateError
              ? e.message.toString()
              : 'No pudimos consultar el pago. Actualiza antes de reintentar.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _open() async {
    if (oceanDemo || _busy || _status['groupActive']==true) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _api(
        'appointments/${widget.appointmentId}/checkout',
        post: true,
      );
      final uri = Uri.parse(result['url'] as String);
      final base = ApiConfig.sessionUri;
      if (uri.scheme != 'https' ||
          uri.host != base.host ||
          uri.port != base.port ||
          uri.path != '/payments/checkout' ||
          uri.userInfo.isNotEmpty) {
        throw StateError('Direccion de pago invalida.');
      }
      _session = uri.fragment;
      if (kIsWeb) {
        // Una segunda pulsacion abre la pestaña directamente desde el gesto.
        if (mounted) {
          setState(() => _checkoutUri = uri);
        }
        return;
      }
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError(
          'No se pudo abrir el navegador. Intentalo nuevamente.',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is StateError ? e.message.toString() : 'No se pudo abrir el pago. Consulta el estado antes de reintentar.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _launchPreparedCheckout() async {
    final uri = _checkoutUri;
    if (oceanDemo || uri == null ||
        _busy ||
        FirebaseAuth.instance.currentUser?.uid != _uid) {
      return;
    }
    // No esperar solicitudes HTTP antes de abrir: Safari puede bloquearlas.
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
        webOnlyWindowName: '_blank',
      );
      if (!opened && mounted) {
        setState(
          () =>
              _error = 'Permite abrir la pestaña de pago e inténtalo de nuevo.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo abrir el pago. Consulta el resultado antes de reintentar.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    final paid = _status['paid'] == true;
    final fixedTotal = s?['total'];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tu pago'),
        actions: [
          IconButton(
            onPressed: _busy ? null : _refresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Consultar resultado',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Text(
              'Todo listo para tu visita.',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            if (s != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s['service'] as String? ?? 'Tu servicio',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      if ((s['description'] as String? ?? '').trim().isNotEmpty)
                        Text(s['description'] as String),
                      const SizedBox(height: 20),
                      Text('Subtotal: ${paymentMoney(s['subtotal'])}'),
                      Text('Descuento: ${paymentMoney(s['discount'])}'),
                      const Divider(height: 32),
                      Text(
                        'Total: ${paymentMoney(s['total'])}',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Icon(
                paid ? Icons.check_circle_outline : Icons.lock_outline,
                key: ValueKey(paid),
                size: 48,
                color: const Color(0xFF76546F),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              paymentLabel(_status),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            if (_busy) const Center(child: CircularProgressIndicator()),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (oceanDemo)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Demostración: el pago online está desactivado. No se realizan cargos.'),
              ),
            if (_status['groupActive']==true) ...[
              const Text('Esta cita pertenece a un pago conjunto. Revisa el resumen de la visita antes de intentar otro cobro.'),
              if(oceanGroupReceipts)
                OutlinedButton.icon(onPressed:_busy?null:()=>Navigator.of(context).push(
                  MaterialPageRoute<void>(builder:(_)=>GroupReceiptScreen(appointmentId:widget.appointmentId))),
                  icon:const Icon(Icons.receipt_long_outlined),label:const Text('Consultar visita agrupada')),
            ],
            if (!oceanDemo && !paid && _status['groupActive']!=true &&
                s != null &&
                _error == null &&
                fixedTotal is num && fixedTotal > 0 &&
                s['status'] == 'confirmed' &&
                ![
                  'refunded',
                  'partially_refunded',
                ].contains(_status['paymentStatus'])) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : kIsWeb && _checkoutUri != null
                    ? _launchPreparedCheckout
                    : _open,
                icon: const Icon(Icons.open_in_new),
                label: Text(
                  kIsWeb && _checkoutUri != null
                      ? 'Abrir pago en otra pestaña'
                      : _status['locked'] == true
                      ? 'Consultar intento en Culqi'
                      : 'Continuar a Culqi',
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Tu horario ya esta reservado. El cobro solo se realiza al completar el formulario de Culqi. Si no pagas online, puedes pagar en el local cuando no haya un cobro en proceso.',
                style: TextStyle(height: 1.5),
              ),
            ],
            if (kIsWeb && _checkoutUri != null) ...[
              const SizedBox(height: 12),
              const Text(
                'Al terminar, vuelve a esta pestaña y pulsa Consultar resultado. Abrir la página no confirma un cobro.',
              ),
            ],
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: const Text('Volver a Ocean'),
            ),
          ],
        ),
      ),
    );
  }
}

