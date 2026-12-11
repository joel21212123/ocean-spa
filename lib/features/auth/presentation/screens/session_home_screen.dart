import 'dart:async';

// Presenta el inicio después de preparar la sesión con la API.
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/layout/ocean_web_layout.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../../admin/presentation/admin_services_screen.dart';
import '../../../admin/operators/operator_panel.dart';
import '../../../reminders/notification_center.dart';
import '../../../reminders/push_device.dart';
import '../../../reminders/push_settings_screen.dart';
import '../../../appointments/presentation/appointments_screen.dart';
import '../../../reminders/appointment_reminders.dart';
import '../../../cart/cart_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../catalog/presentation/widgets/catalog_content.dart';
import '../../../profile/data/customer_profile.dart';
import '../../../profile/presentation/profile_screen.dart';
import '../../../profile/presentation/personal_preferences_screen.dart';
import '../../data/services/api_session_service.dart';
import '../controllers/ctrl_api_session.dart';
import '../controllers/ctrl_register.dart';

// Permite entrar con una sesión validada y cerrar la cuenta.
class SessionHomeScreen extends ConsumerStatefulWidget {
  const SessionHomeScreen({required this.onSignedOut, super.key});

  final VoidCallback onSignedOut;

  @override
  ConsumerState<SessionHomeScreen> createState() => _SessionHomeScreenState();
}

// Conserva únicamente el estado visual del cierre de sesión.
class _SessionHomeScreenState extends ConsumerState<SessionHomeScreen> {
  int _tab = 0;
  final Set<int> _visited = {0};
  bool _signingOut = false;
  String? _signOutError;

  StreamSubscription<RemoteMessage>? _pushForeground;
  StreamSubscription<RemoteMessage>? _pushOpened;

  @override
  void initState() {
    super.initState();
    if(!OceanPushDevice.supported)return;
    final uid=FirebaseAuth.instance.currentUser?.uid;
    bool same()=>mounted && uid!=null && FirebaseAuth.instance.currentUser?.uid==uid;
    _pushForeground=FirebaseMessaging.onMessage.listen((_){
      if(!mounted || !same() || _signingOut)return;
      ref.invalidate(oceanNoticeProvider);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:Text('Tienes un aviso de Ocean. Consulta el centro de avisos.')));
    });
    void route(RemoteMessage message){
      if(!same() || _signingOut)return;
      ref.invalidate(oceanNoticeProvider);
      if(message.data['route']=='appointments'){
        _select(2);
      } else if(message.data['route']=='notifications'){
        Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const NotificationCenterScreen()));
      }
    }
    _pushOpened=FirebaseMessaging.onMessageOpenedApp.listen(route);
    WidgetsBinding.instance.addPostFrameCallback((_)async{
      if(!same())return;
      try{
        await ref.read(apiSessionProvider.future);
        if(!same())return;
        final initial=await FirebaseMessaging.instance.getInitialMessage();
        if(initial!=null)route(initial);
        if(same())await OceanPushDevice.restore();
      }catch(_){}
    });
  }

  @override
  void dispose(){
    _pushForeground?.cancel();
    _pushOpened?.cancel();
    super.dispose();
  }

  // Cierra la cuenta antes de regresar al acceso.
  Future<void> _signOut() async {
    if (_signingOut) {
      return;
    }

    setState(() {
      _signingOut = true;
      _signOutError = null;
    });

    try {
      await AppointmentReminders.cancelAll();
      await OceanPushDevice.beforeSignOut();
      await ref.read(authServiceProvider).signOut();

      if (!mounted) {
        return;
      }

      widget.onSignedOut();
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _signingOut = false;
        _signOutError = 'No se pudo cerrar la sesión. Inténtalo nuevamente.';
      });
    }
  }

  // Expone únicamente errores preparados para el usuario.
  String _errorMessage(Object error) {
    if (error is ApiSessionException) {
      return error.message;
    }

    return 'No pudimos preparar tu acceso. Inténtalo nuevamente.';
  }

  void _select(int value) {
    if (_signingOut) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _tab = value;
      _visited.add(value);
    });
  }

  Widget _scrollPage(String key, Widget child) {
    final catalogPage = key == 'explore' || key == 'favorites';

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 1000
            ? 40.0
            : constraints.maxWidth >= 600
            ? 28.0
            : 20.0;

        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: catalogPage
                ? (kIsWeb
                    ? constraints.maxWidth.clamp(0.0, OceanWebLayout.maxContentWidth).toDouble()
                    : constraints.maxWidth)
                : constraints.maxWidth.clamp(0.0, 760.0).toDouble(),
            child: SingleChildScrollView(
              key: PageStorageKey(key),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 28),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Widget _account() {
    final user = FirebaseAuth.instance.currentUser;
    final profile = user == null
        ? null
        : ref.watch(customerProfileProvider(user.uid)).asData?.value;
    final name = profile?.name ?? user?.displayName?.trim();
    return _scrollPage(
      'account',
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          const CircleAvatar(
            radius: 36,
            backgroundColor: Color(0xFFF2EAF0),
            child: Icon(
              Icons.person_outline_rounded,
              size: 36,
              color: Color(0xFF76546F),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            name == null || name.isEmpty ? 'Tu espacio en Ocean' : name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF776D78)),
          ),
          const SizedBox(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.badge_outlined),
            title: const Text('Mi perfil'),
            subtitle: const Text('Nombre y teléfono para tus citas'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final saved = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
              if (saved == true && mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Perfil actualizado.')),
                );
              }
            },
          ),
          if (oceanProfilePreferences) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.tune),
              title: const Text('Preferencias personales'),
              subtitle: const Text('Alias, identidad, cumpleaños y avisos voluntarios'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const PersonalPreferencesScreen(),
              )),
            ),
          ],
          const Divider(height: 28),
          const AdminEntry(),
          if (oceanOperatorRoles) ...[
            const OperatorEntry(),
            if (user != null) ExpansionTile(
              tilePadding:EdgeInsets.zero,
              title:const Text('Identificador de mi cuenta'),
              subtitle:const Text('Para vincular una cuenta de trabajador'),
              children:[SelectableText(user.uid)],
            ),
          ],
          if (oceanNotificationCenter) const NotificationCenterEntry(),
          const RemotePushEntry(),

          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_note_outlined),
            title: const Text('Mis citas'),
            subtitle: const Text('Próximas visitas e historial'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _select(2),
          ),
          const Divider(height: 28),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.favorite_border),
            title: const Text('Favoritos'),
            subtitle: const Text('Servicios que guardaste para después'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _select(1),
          ),
          const SizedBox(height: 32),
          if (_signOutError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _signOutError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _signingOut ? null : _signOut,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(_signingOut ? 'Cerrando sesión…' : 'Cerrar sesión'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(apiSessionProvider);
    final desktop = kIsWeb && OceanWebLayout.isDesktop(MediaQuery.sizeOf(context).width);
    final showNavigation = session.asData != null;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _select(0);
        }
      },
      child: Scaffold(
        appBar: !desktop && _tab == 2 && showNavigation
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                backgroundColor: const Color(0xFFFFFCFA),
                surfaceTintColor: Colors.transparent,
                titleSpacing: 20,
                actions: [if (showNavigation && oceanNotificationCenter) const NotificationCenterButton(),if (showNavigation) const OceanCartButton()],
                title: Row(
                  children: [
                    Image.asset(
                      'assets/images/ocean_symbol.png',
                      width: 32,
                      height: 32,
                      color: const Color(0xFF2B1029),
                      colorBlendMode: BlendMode.srcIn,
                    ),
                    const SizedBox(width: 10),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OCEAN',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 21,
                            letterSpacing: 2,
                          ),
                        ),
                        Text(
                          'BEAUTY & SPA',
                          style: TextStyle(fontSize: 8, letterSpacing: 2),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
        backgroundColor: const Color(0xFFFFFCFA),
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (desktop && showNavigation) ...[
                OceanWebNavigation(
                  selectedIndex: _tab,
                  onSelected: _signingOut ? null : _select,
                ),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                key: const ValueKey('session-content'),
                child: session.when(
            loading: () => const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text('Preparando tu acceso…'),
                ],
              ),
            ),
            error: (error, stack) => _scrollPage(
              'session-error',
              Column(
                children: [
                  const SizedBox(height: 48),
                  const Icon(Icons.cloud_off_outlined, size: 40),
                  const SizedBox(height: 20),
                  Text(_errorMessage(error), textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _signingOut
                        ? null
                        : () => ref.invalidate(apiSessionProvider),
                    child: const Text('Reintentar'),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _signingOut ? null : _signOut,
                    child: const Text('Cerrar sesión'),
                  ),
                  if (_signOutError != null) Text(_signOutError!),
                ],
              ),
            ),
            data: (_) => IndexedStack(
              index: _tab,
              children: [
                _scrollPage('explore', const CatalogContent()),
                _visited.contains(1)
                    ? _scrollPage(
                        'favorites',
                        const CatalogContent(favoritesOnly: true),
                      )
                    : const SizedBox.shrink(),
                _visited.contains(2)
                    ? const AppointmentsScreen(embedded: true)
                    : const SizedBox.shrink(),
                _visited.contains(3) ? _account() : const SizedBox.shrink(),
              ],
            ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: desktop || !showNavigation
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _signingOut ? null : _select,
                backgroundColor: Colors.white,
                indicatorColor: const Color(0xFFF2EAF0),
                elevation: 0,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.search_rounded),
                    selectedIcon: Icon(Icons.travel_explore_rounded),
                    label: 'Explorar',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.favorite_border_rounded),
                    selectedIcon: Icon(Icons.favorite_rounded),
                    label: 'Favoritos',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.calendar_today_outlined),
                    selectedIcon: Icon(Icons.event_available),
                    label: 'Mis citas',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Cuenta',
                  ),
                ],
              ),
      ),
    );
  }
}


