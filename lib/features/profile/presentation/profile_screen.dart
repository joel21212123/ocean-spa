import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/customer_profile.dart';
import '../../auth/presentation/controllers/ctrl_api_session.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({this.forBooking = false, super.key});
  final bool forBooking;
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_uid == null) {
        throw const ProfileException('Tu sesión terminó. Vuelve al inicio.');
      }
      await ref.read(apiSessionProvider.future);
      final profile = await CustomerProfiles.load(_uid);
      if (!mounted) {
        return;
      }
      _name.text =
          profile?.name ?? FirebaseAuth.instance.currentUser?.displayName ?? '';
      _phone.text = profile?.phone ?? '';
    } catch (error) {
      if (mounted) {
        setState(() => _error = profileError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_uid == null) {
        throw const ProfileException('Tu sesión terminó. Vuelve al inicio.');
      }
      await ref.read(apiSessionProvider.future);
      await CustomerProfiles.save(_uid, _name.text, _phone.text);
      if (!mounted) {
        return;
      }
      ref.invalidate(customerProfileProvider(_uid));
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = profileError(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Mi perfil'),
        automaticallyImplyLeading: !_saving,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(
                            Icons.person_outline_rounded,
                            size: 48,
                            color: Color(0xFF76546F),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            widget.forBooking
                                ? 'Un dato antes de tu cita'
                                : 'Tus datos en Ocean',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            widget.forBooking
                                ? 'Ya iniciaste sesión. Indica el nombre con el que te atenderemos. Al guardar volverás a tu selección; el horario se comprobará al confirmar.'
                                : 'Este nombre aparecerá en tus citas. Puedes actualizarlo cuando lo necesites.',
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _name,
                            enabled: !_saving,
                            maxLength: 100,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            decoration: const InputDecoration(
                              labelText: 'Nombre para tus citas',
                            ),
                            validator: (value) =>
                                (value?.trim().runes.length ?? 0) < 2
                                ? 'Escribe un nombre de al menos 2 caracteres.'
                                : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _phone,
                            enabled: !_saving,
                            maxLength: 25,
                            keyboardType: TextInputType.phone,
                            autofillHints: const [
                              AutofillHints.telephoneNumber,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Teléfono (opcional)',
                              helperText: 'Para que el spa pueda contactarte sobre tu cita.',
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (text.isEmpty) {
                                return null;
                              }
                              final digits = text.replaceAll(RegExp(r'\D'), '');
                              if (!RegExp(r'^\+?[0-9 ()-]+$').hasMatch(text) ||
                                  digits.length < 7 ||
                                  digits.length > 15) {
                                return 'Escribe un teléfono válido o deja este campo vacío.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
                          if (_error != null) ...[
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _saving ? null : _load,
                              child: const Text('Volver a consultar perfil'),
                            ),
                            const SizedBox(height: 12),
                          ],
                          FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded),
                            label: Text(
                              _saving
                                  ? 'Guardando…'
                                  : widget.forBooking
                                  ? 'Guardar y volver a mi reserva'
                                  : 'Guardar perfil',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
}
