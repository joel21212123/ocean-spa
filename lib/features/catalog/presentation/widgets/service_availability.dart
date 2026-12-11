// Consulta horarios reales y permite elegir hora y especialista.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../../core/widgets/ocean_web_booking.dart';

import 'location_card.dart';

// Ocean: resumen y mapa integrados v1
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'dart:async';

import '../../../auth/presentation/controllers/ctrl_api_session.dart';
import '../../../reminders/notification_center.dart';

typedef AvailabilityRequest = ({String serviceId, String date, String userId});

class ServiceSlot {
  const ServiceSlot({
    required this.specialistId,
    required this.specialistName,
    required this.locationId,
    required this.address,
    required this.startsAt,
    required this.startLabel,
    required this.endLabel,
  });

  final String specialistId;
  final String specialistName;
  final String locationId;
  final String address;
  final DateTime startsAt;
  final String startLabel;
  final String endLabel;

  String get timeKey => startsAt.toUtc().toIso8601String();

  factory ServiceSlot.fromJson(Map<String, dynamic> json) {
    return ServiceSlot(
      specialistId: json['specialist_id'] as String,
      specialistName: json['specialist_name'] as String,
      locationId: json['location_id'] as String,
      address: json['location_address'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String),
      startLabel: json['local_start'] as String,
      endLabel: json['local_end'] as String,
    );
  }
}

final serviceAvailabilityProvider = FutureProvider.autoDispose
    .family<List<ServiceSlot>, AvailabilityRequest>((ref, request) async {
      await ref.watch(apiSessionProvider.future);

      if (!ref.mounted) {
        return const <ServiceSlot>[];
      }

      if (FirebaseAuth.instance.currentUser?.uid != request.userId) {
        throw StateError('La sesión cambió.');
      }

      final result = await Supabase.instance.client
          .rpc(
            'get_service_availability',
            params: {'p_service': request.serviceId, 'p_date': request.date},
          )
          .timeout(const Duration(seconds: 30));

      if (FirebaseAuth.instance.currentUser?.uid != request.userId) {
        throw StateError('La sesión cambió.');
      }

      return (result as List)
          .map(
            (row) =>
                ServiceSlot.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(growable: false);
    });

class ServiceAvailability extends ConsumerStatefulWidget {
  const ServiceAvailability({
    required this.serviceId,
    this.onReview,
    super.key,
  });

  final String serviceId;
  final ValueChanged<ServiceSlot>? onReview;

  @override
  ConsumerState<ServiceAvailability> createState() =>
      _ServiceAvailabilityState();
}

class _ServiceAvailabilityState extends ConsumerState<ServiceAvailability>
    with WidgetsBindingObserver {
  late DateTime _date;
  Timer? _timer;

  String? _selectedSpecialist;
  String? _selectedTime;
  String? _notice;
  bool _watchSlots = false;
  bool _savingWatch = false;
  String? _watchSpecialist;
  Set<String>? _lastWatchedSlots;
  int _visibleCount = 6;

  static const _soft = Color(0xFFF2EAF0);
  static const _muted = Color(0xFF776D78);

  DateTime _todayInPeru() {
    final now = DateTime.now().toUtc().subtract(const Duration(hours: 5));
    return DateTime(now.year, now.month, now.day);
  }

  String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _dateLabel(DateTime date) {
    const days = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];

    const months = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];

    return '${days[date.weekday - 1]}, ${date.day} '
        'de ${months[date.month - 1]}';
  }

  AvailabilityRequest _request(String userId) =>
      (serviceId: widget.serviceId, date: _dateKey(_date), userId: userId);

  @override
  void initState() {
    super.initState();
    _date = _todayInPeru();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!mounted) {
        return;
      }

      _refresh();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  void _refresh() {
    if (!mounted) {
      return;
    }

    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) {
      return;
    }

    final today = _todayInPeru();

    if (_date.isBefore(today)) {
      setState(() {
        _date = today;
        _selectedSpecialist = null;
        _selectedTime = null;
        _visibleCount = 6;
        _notice = null;
      });
    }

    final provider = serviceAvailabilityProvider(_request(userId));

    // Evita iniciar otra consulta mientras una sigue pendiente.
    if (!ref.read(provider).isLoading) {
      ref.invalidate(provider);
    }
  }

  Future<void> _chooseDate() async {
    final today = _todayInPeru();
    final lastDay = today.add(const Duration(days: 90));
    final initial = _date.isBefore(today)
        ? today
        : _date.isAfter(lastDay)
        ? lastDay
        : _date;

    final chosen = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: lastDay,
      helpText: 'ELIGE LA FECHA DE TU VISITA',
      cancelText: 'Cancelar',
      confirmText: 'Elegir',
    );

    if (!mounted || chosen == null || chosen == _date) {
      return;
    }

    setState(() {
      _date = chosen;
      _selectedSpecialist = null;
      _selectedTime = null;
      _visibleCount = 6;
      _notice = null;
      _watchSlots = false;
      _lastWatchedSlots = null;
    });
  }

  // Descarta una selección cuando la nueva consulta ya no la ofrece.
  void _checkSelection(List<ServiceSlot> slots) {
    if (_selectedSpecialist == null) {
      return;
    }

    final specialistStillAvailable = slots.any(
      (slot) => slot.specialistId == _selectedSpecialist,
    );

    final timeStillAvailable =
        _selectedTime == null ||
        slots.any(
          (slot) =>
              slot.specialistId == _selectedSpecialist &&
              slot.timeKey == _selectedTime,
        );

    if (specialistStillAvailable && timeStillAvailable) {
      return;
    }

    setState(() {
      if (!specialistStillAvailable) {
        _selectedSpecialist = null;
      }

      _selectedTime = null;
      _visibleCount = 6;
      _notice = 'La disponibilidad cambió. Elige otra opción.';
    });
  }

  void _compareWatchedSlots(List<ServiceSlot> slots) {
    if (!_watchSlots) return;
    final current = slots.where((slot) => _watchSpecialist == null || slot.specialistId == _watchSpecialist)
        .map((slot) => '${slot.specialistId}|${slot.timeKey}').toSet();
    final before = _lastWatchedSlots;
    _lastWatchedSlots = current;
    if (before == null || !mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (current.difference(before).isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Se abrió un nuevo horario. Consulta la disponibilidad antes de reservar.'),
      ));
    } else if (before.isNotEmpty && current.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('La disponibilidad del especialista cambió. Elige otra opción.'),
      ));
    }
  }

  Future<void> _saveWatch(String uid) async {
    if (_savingWatch || FirebaseAuth.instance.currentUser?.uid != uid) return;
    final date=_dateKey(_date);
    final specialist=_selectedSpecialist;
    setState(()=>_savingWatch=true);
    try {
      await ref.read(apiSessionProvider.future);
      if(!mounted || FirebaseAuth.instance.currentUser?.uid!=uid)return;
      await Supabase.instance.client.rpc('ocean_watch_availability',params:{
        'p_service':widget.serviceId,'p_day':date,'p_specialist':specialist,
      }).timeout(const Duration(seconds:25));
      if(mounted && FirebaseAuth.instance.currentUser?.uid==uid){
        ref.invalidate(oceanWatchListProvider);
        ref.invalidate(oceanNoticeProvider);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Aviso guardado para $date. Consulta Centro de avisos cuando vuelvas a Ocean.')));
      }
    }catch(e){
      if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e is PostgrestException && e.code=='22023'?e.message:'No pudimos guardar el aviso. Reintentar no duplica la suscripción.')));
    }finally{if(mounted)setState(()=>_savingWatch=false);}
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return const Text('Inicia sesión para consultar los horarios.');
    }

    final provider = serviceAvailabilityProvider(_request(userId));
    final availability = ref.watch(provider);

    ref.listen(provider, (previous, next) {
      if (!next.isLoading && !next.hasError) {
        final slots = next.asData?.value;
        if (slots != null) {
          _checkSelection(slots);
          _compareWatchedSlots(slots);
        }
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 40),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Reserva tu cita',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'Actualizar disponibilidad',
              onPressed: availability.isLoading ? null : _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Elige la fecha y quién te atenderá. '
          'Te mostraremos sus próximos horarios libres.',
          style: TextStyle(color: _muted, height: 1.5),
        ),
        const SizedBox(height: 18),
        const OceanBookingStepHeading(number: 1, title: 'Elige la fecha'),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _chooseDate,
          icon: const Icon(Icons.calendar_month_outlined),
          label: Text(_dateLabel(_date)),
        ),
        const SizedBox(height: 8),
        const Text(
          'Hora local de Perú',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 12),
        ),
        const SizedBox(height: 20),
        if (_notice != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _notice!,
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          const SizedBox(height: 12),
        ],
        availability.when(
          // Conserva el contenido durante la actualización periódica.
          skipLoadingOnRefresh: true,
          skipLoadingOnReload: false,
          skipError: false,
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Column(
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('Consultando horarios disponibles…'),
              ],
            ),
          ),
          error: (_, _) => Column(
            children: [
              const Icon(Icons.cloud_off_outlined, size: 30),
              const SizedBox(height: 12),
              const Text(
                'No pudimos actualizar los horarios. '
                'Comprueba tu conexión e inténtalo nuevamente.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: _refresh, child: const Text('Reintentar')),
            ],
          ),
          data: (slots) =>
              _buildOptions(slots, updating: availability.isLoading),
        ),
        if (oceanAvailabilityWatches) ...[
          const SizedBox(height:12),
          OutlinedButton.icon(
            onPressed:_savingWatch || availability.asData==null?null:()=>_saveWatch(userId),
            icon:const Icon(Icons.notifications_active_outlined),
            label:Text(_savingWatch?'Guardando aviso…':_selectedSpecialist==null?'Guardar aviso de nuevos horarios':'Guardar aviso de este especialista'),
          ),
          const Text('Ocean comprobará posibles nuevos horarios al abrir la aplicación. Puedes retirar tus avisos en el Centro de avisos. No reserva el turno.',style:TextStyle(color:_muted,fontSize:12)),
        ],
      ],
    );
  }

  Widget _buildOptions(List<ServiceSlot> slots, {required bool updating}) {
    final specialists = <String, String>{
      for (final slot in slots) slot.specialistId: slot.specialistName,
    };

    // Elimina posibles duplicados y ordena por hora.
    final uniqueTimes = <String, ServiceSlot>{
      for (final slot in slots)
        if (slot.specialistId == _selectedSpecialist) slot.timeKey: slot,
    };

    final times = uniqueTimes.values.toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final visibleTimes = times.take(_visibleCount).toList();
    final selected = uniqueTimes[_selectedTime];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 3,
          child: updating ? const LinearProgressIndicator() : null,
        ),
        const SizedBox(height: 12),
        if (slots.isEmpty) ...[
          const Icon(Icons.event_busy_outlined, size: 32),
          const SizedBox(height: 12),
          const Text(
            'No hay horarios disponibles para este servicio '
            'en la fecha elegida.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _chooseDate,
            child: const Text('Buscar otro día'),
          ),
        ] else ...[
          const OceanBookingStepHeading(number: 2, title: 'Elige un especialista'),
          const SizedBox(height: 6),
          const Text(
            'Especialistas con disponibilidad en esta fecha.',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final specialist in specialists.entries)
                ChoiceChip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text(specialist.value),
                  selected: _selectedSpecialist == specialist.key,
                  selectedColor: const Color(0xFFEADDE7),
                  onSelected: updating
                      ? null
                      : (chosen) {
                          setState(() {
                            _selectedSpecialist = chosen
                                ? specialist.key
                                : null;
                            _selectedTime = null;
                            _visibleCount = 6;
                            _notice = null;
                          });
                        },
                ),
            ],
          ),
          if (_selectedSpecialist != null && times.isNotEmpty) ...[
            const SizedBox(height: 24),
            const OceanBookingStepHeading(number: 3, title: 'Elige tu horario'),
            const SizedBox(height: 6),
            const Text(
              'Cada opción muestra el inicio y el final del servicio.',
              style: TextStyle(color: _muted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in visibleTimes)
                  ChoiceChip(
                    label: Text('${slot.startLabel} – ${slot.endLabel}'),
                    selected: _selectedTime == slot.timeKey,
                    selectedColor: const Color(0xFFEADDE7),
                    onSelected: updating
                        ? null
                        : (chosen) {
                            setState(() {
                              _selectedTime = chosen ? slot.timeKey : null;
                              _notice = null;
                            });
                          },
                  ),
              ],
            ),
            if (times.length > _visibleCount) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: updating
                    ? null
                    : () {
                        setState(() => _visibleCount += 6);
                      },
                icon: const Icon(Icons.expand_more_rounded),
                label: const Text('Ver más horarios'),
              ),
            ],
            if (_visibleCount > 6) ...[
              TextButton(
                onPressed: updating
                    ? null
                    : () {
                        setState(() {
                          // Evita dejar seleccionado un horario oculto.
                          final remainsVisible = times
                              .take(6)
                              .any((slot) => slot.timeKey == _selectedTime);

                          if (!remainsVisible) {
                            _selectedTime = null;
                          }

                          _visibleCount = 6;
                        });
                      },
                child: const Text('Mostrar menos'),
              ),
            ],
          ],
        ],
        if (selected != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _soft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tu selección',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(selected.specialistName),
                const SizedBox(height: 6),
                Text(_dateLabel(_date)),
                const SizedBox(height: 6),
                Text('${selected.startLabel} – ${selected.endLabel}'),
                const SizedBox(height: 6),
                Text(selected.address),
                const SizedBox(height: 12),
                const Text(
                  'Seleccionar este horario no reserva el cupo.',
                  style: TextStyle(fontSize: 12, color: _muted),
                ),
              ],
            ),
          ),
        ],
        if (selected == null && widget.onReview != null && slots.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            _selectedSpecialist == null
              ? 'Elige un especialista para consultar sus horarios.'
              : 'Selecciona un horario para continuar.',
            style: const TextStyle(color: _muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          const FilledButton(onPressed: null, child: Text('Continuar a la revisión')),
        ],
        if (selected != null) ...[
          const SizedBox(height: 16),
          LocationCard(locationId: selected.locationId),
          const SizedBox(height: 16),
          if (widget.onReview != null)
            FilledButton.icon(
              onPressed: updating ? null : () => widget.onReview!(selected),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Continuar a la revisión'),
            ),
        ],
        const SizedBox(height: 12),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: _watchSlots,
          title: const Text('Avisarme de nuevos horarios'),
          subtitle: Text(_watchSlots && _watchSpecialist != null
            ? 'Vigilando el especialista elegido mientras esta pantalla está abierta.'
            : 'Aviso en pantalla, para esta fecha. No garantiza un cupo.'),
          onChanged: (value) {
            setState(() {
              _watchSlots = value;
              _watchSpecialist = value ? _selectedSpecialist : null;
              _lastWatchedSlots = null;
            });
            if (value) _compareWatchedSlots(slots);
          },
        ),
        const SizedBox(height: 16),
        const Text(
          'La disponibilidad se actualiza automáticamente '
          'mientras estás en esta pantalla.',
          textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }
}

