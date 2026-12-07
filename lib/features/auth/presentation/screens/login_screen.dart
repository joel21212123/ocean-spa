// Compone el acceso visual y comunica las acciones secundarias al router.
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../../../../app/theme/ocean_theme.dart';
import '../../../../core/layout/adaptive_content.dart';
import '../../../../core/layout/ocean_web_layout.dart';
import '../../../../core/widgets/ocean_welcome_art.dart';
import '../animations/login_animation.dart';
import '../animations/ocean_web_entrance.dart';
import '../widgets/login_form.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../controllers/ctrl_login.dart';
import '../controllers/ctrl_verify_email.dart';

// Presenta el formulario de acceso y sus enlaces sin simular una sesión.
class LoginScreen extends ConsumerStatefulWidget {
  // Recibe las acciones para crear cuenta y recuperar contraseña.
  const LoginScreen({
    required this.onSignUp,
    required this.onRecover,
    super.key,
  });

  final VoidCallback onSignUp;
  final VoidCallback onRecover;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _showForm = false;
  VoidCallback get onSignUp => widget.onSignUp;
  VoidCallback get onRecover => widget.onRecover;

  Widget _loginEntrance({required Widget child}) => kIsWeb
      ? OceanWebEntrance(child: child)
      : LoginAnimation(child: child);
  // Distribuye el contenido con desplazamiento al aparecer el teclado.
  // Observa el acceso y abre el destino correspondiente.
  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(
      loginControllerProvider.select((state) => state.isLoading),
    );

    ref.listen<AsyncValue<LoginDestination?>>(loginControllerProvider, (
      previous,
      next,
    ) {
      final destination = next.asData?.value;
      if (destination == null) {
        return;
      }

      if (destination == LoginDestination.verifyEmail) {
        ref.invalidate(verifyEmailControllerProvider);
        context.go('/verify-email');
      } else {
        context.go('/home');
      }
    });
    if (kIsWeb && OceanWebLayout.isDesktop(MediaQuery.sizeOf(context).width)) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 11,
                      child: OceanWebEntrance(
                        fromOffset: const Offset(-28, 10),
                        child: Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFF4E1EA), Color(0xFFFFF8F3)],
                          ),
                          borderRadius: BorderRadius.circular(32),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OCEAN  •  BEAUTY & SPA',
                              style: TextStyle(
                                color: OceanTheme.plum,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                                fontSize: 12,
                              ),
                            ),
                            SizedBox(height: 24),
                            Text(
                              'Belleza que se siente.\nTiempo para ti.',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: 44,
                                height: 1.1,
                                color: OceanTheme.plum,
                              ),
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Encuentra tus servicios favoritos y organiza tus próximas visitas en un solo lugar.',
                              style: TextStyle(
                                color: Color(0xFF776D78),
                                fontSize: 16,
                                height: 1.5,
                              ),
                            ),
                            SizedBox(height: 12),
                            OceanWelcomeArt(),
                          ],
                        ),
                      ),
                      ),
                    ),
                    const SizedBox(width: 32),
                    Expanded(
                      flex: 9,
                      child: OceanWebEntrance(
                        delayFraction: .22,
                        fromOffset: const Offset(28, 12),
                        child: Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Image.asset(
                                  'assets/images/ocean_symbol.png',
                                  width: 54,
                                  height: 54,
                                  color: OceanTheme.plum,
                                  colorBlendMode: BlendMode.srcIn,
                                  semanticLabel: 'Ocean Beauty & Spa',
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text('Bienvenido a Ocean',
                                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  color: OceanTheme.plum,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Inicia sesión para explorar y gestionar tus citas.',
                                style: TextStyle(color: Color(0xFF776D78), height: 1.5),
                              ),
                              const SizedBox(height: 28),
                              const LoginForm(),
                              const SizedBox(height: 8),
                              TextButton(
                                onPressed: loading ? null : onRecover,
                                child: const Text('¿Olvidaste tu contraseña?'),
                              ),
                              const Divider(height: 28),
                              OutlinedButton(
                                onPressed: loading ? null : onSignUp,
                                child: const Text('Crear cuenta'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (!_showForm) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: _loginEntrance(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const OceanWelcomeArt(),
                      const SizedBox(height: 24),
                      const Text(
                        'Belleza que se siente.\nTiempo para ti.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 35,
                          height: 1.1,
                          color: OceanTheme.plum,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Encuentra tu servicio, elige tu momento y deja que Ocean cuide de ti.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: Color(0xFF776D78),
                        ),
                      ),
                      const SizedBox(height: 28),
                      FilledButton(
                        onPressed: () => setState(() => _showForm = true),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Iniciar sesión'),
                            SizedBox(width: 12),
                            Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: onSignUp,
                        child: const Text('Crear una cuenta'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Volver a la bienvenida',
          onPressed: loading ? null : () => setState(() => _showForm = false),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: AdaptiveContent(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: _loginEntrance(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/images/ocean_symbol.png',
                    width: 90,
                    height: 90,
                    color: OceanTheme.plum,
                    colorBlendMode: BlendMode.srcIn,
                    semanticLabel: 'Símbolo de Ocean Beauty & Spa',
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'OCEAN',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 32,
                    letterSpacing: 3,
                    color: OceanTheme.plum,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Inicia sesión para gestionar tus citas',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 28),
                const LoginForm(),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: loading ? null : onRecover,
                  child: const Text('¿Olvidaste tu contraseña?'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: loading ? null : onSignUp,
                  child: const Text('Crear cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
