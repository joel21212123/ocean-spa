import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_config.dart';

// La compilación de presentación nunca inicia cobros electrónicos.
const oceanDemo = bool.fromEnvironment('OCEAN_DEMO', defaultValue: false);

String paymentMoney(dynamic cents) => cents == null
    ? 'Por cotizar'
    : 'S/ ${((cents as num) / 100).toStringAsFixed(2)}';
String paymentLabel(Map<String, dynamic> p) {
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
  final _pages = PageController(viewportFraction: .9);
  int _index = 0;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
        child: Text(
          'A tu manera.',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
        ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24),
        child: Text(
          'Elige cómo quieres pagar tu visita. Desliza o pulsa una opción.',
        ),
      ),
      const SizedBox(height: 24),
      SizedBox(
        height: 300,
        child: PageView.builder(
          controller: _pages,
          itemCount: oceanDemo ? 1 : 2,
          onPageChanged: (v) => setState(() => _index = v),
          itemBuilder: (context, i) => Semantics(
            selected: _index == i,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: i == 0
                      ? [const Color(0xFFF2EAF0), const Color(0xFFE2D0DE)]
                      : [const Color(0xFF482344), const Color(0xFF251126)],
                ),
              ),
              child: DefaultTextStyle(
                style: TextStyle(
                  color: i == 0 ? const Color(0xFF2B162D) : Colors.white,
                  fontSize: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      i == 0
                          ? Icons.storefront_outlined
                          : Icons.credit_card_outlined,
                      size: 38,
                      color: i == 0 ? const Color(0xFF76546F) : Colors.white,
                    ),
                    const Spacer(),
                    Text(
                      i == 0 ? 'Pagar en el local' : 'Pagar ahora',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      i == 0
                          ? 'Confirma tu horario. Paga cuando visites Ocean.'
                          : 'Tarjeta o Yape mediante Culqi. Revisa el total antes de pagar.',
                    ),
                    const SizedBox(height: 16),
                    Text(
                      i == 0 ? 'HOY · S/ 0.00' : 'PAGO ONLINE',
                      style: const TextStyle(fontSize: 12, letterSpacing: 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Wrap(
        alignment: WrapAlignment.center,
        runSpacing: 8,
        children: List.generate(
          oceanDemo ? 1 : 2,
          (i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(i == 0 ? 'En el local' : 'Pagar ahora'),
              selected: _index == i,
              onSelected: (_) {
                if (!_pages.hasClients) {
                  return;
                }
                if (MediaQuery.of(context).disableAnimations) {
                  _pages.jumpToPage(i);
                } else {
                  _pages.animateToPage(
                    i,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                  );
                }
              },
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(24),
        child: FilledButton(
          onPressed: () => widget.onSelected(!oceanDemo && _index == 1),
          child: const Text('Revisar mi reserva'),
        ),
      ),
    ],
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
      if (_session != null) {
        await _api('status', post: true, body: {'session': _session});
      }
      final result = await Supabase.instance.client
          .rpc('ocean_payment_status', params: {'p_id': widget.appointmentId})
          .timeout(const Duration(seconds: 30));
      final summary = await _api('appointments/${widget.appointmentId}');
      if (mounted && FirebaseAuth.instance.currentUser?.uid == _uid) {
        setState(() {
          _status = Map<String, dynamic>.from(result as Map);
          _summary = summary;
        });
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
    if (oceanDemo || _busy) {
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
            if (!oceanDemo && !paid &&
                s != null &&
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
