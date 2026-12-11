import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'push_device.dart';

/// Por dispositivo; no sustituye la consulta actual de Mis citas.
abstract final class AppointmentReminders {
  static const _channel = MethodChannel('ocean/appointment_reminders');
  static bool get supported => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<bool> schedule(String id, DateTime startsAt) async {
    if (!supported || !startsAt.isAfter(DateTime.now())) return false;
    final now = DateTime.now();
    final ideal = startsAt.subtract(const Duration(hours: 1));
    final when = ideal.isAfter(now) ? ideal : now.add(const Duration(seconds: 5));
    if (!when.isBefore(startsAt)) return false;
    return await _channel.invokeMethod<bool>('schedule', {
      'id': id,
      'when': when.millisecondsSinceEpoch,
      'startsAt': startsAt.millisecondsSinceEpoch,
    }) ?? false;
  }

  static Future<bool> cancel(String id) async {
    if (!supported) return false;
    try { await _channel.invokeMethod<void>('cancel', {'id': id}); return true; } catch (_) { return false; }
  }

  static Future<void> cancelAll() async {
    if (supported) {
      try { await _channel.invokeMethod<void>('cancelAll'); } catch (_) {}
    }
  }
}

class AppointmentReminderButton extends StatefulWidget {
  const AppointmentReminderButton({
    required this.appointmentId, required this.startsAt, required this.uid, super.key,
  });
  final String appointmentId;
  final DateTime startsAt;
  final String uid;

  @override
  State<AppointmentReminderButton> createState() => _AppointmentReminderButtonState();
}

class _AppointmentReminderButtonState extends State<AppointmentReminderButton> {
  bool _busy = false;
  Future<void> _schedule() async {
    if (_busy || !mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    setState(() => _busy = true);
    String message;
    try {
      final remote = await OceanPushDevice.localAppointmentAlerts();
      if (!mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
      if (remote) {
        message = 'Ya tienes recordatorios remotos activados; no se creó otro recordatorio local.';
      } else {
        bool scheduled = await AppointmentReminders.schedule(widget.appointmentId, widget.startsAt);
        if (FirebaseAuth.instance.currentUser?.uid != widget.uid) {
          await AppointmentReminders.cancel(widget.appointmentId);
          scheduled = false;
        }
        message = scheduled
            ? 'Recordatorio programado en este dispositivo. Comprueba Mis citas si hay cambios.'
            : 'No se pudo programar. Revisa el permiso de notificaciones y vuelve a intentar.';
      }
    } catch (_) {
      message = 'No se pudo programar. Revisa el permiso de notificaciones y vuelve a intentar.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted || FirebaseAuth.instance.currentUser?.uid != widget.uid) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!AppointmentReminders.supported || !widget.startsAt.isAfter(DateTime.now())) {
      return const SizedBox.shrink();
    }
    return Wrap(
      spacing: 8,
      children: [
        TextButton.icon(
          onPressed: _busy ? null : _schedule,
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('Recordarme 1 hora antes'),
        ),
        TextButton(
          onPressed: _busy ? null : () async {
            final removed = await AppointmentReminders.cancel(widget.appointmentId);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(removed ? 'Recordatorio retirado de este dispositivo.' : 'No se pudo retirar el recordatorio. Reintenta.')),
            );
          },
          child: const Text('Quitar recordatorio'),
        ),
      ],
    );
  }
}

