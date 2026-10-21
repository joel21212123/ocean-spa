// Define las rutas y comprueba la sesión al navegar.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/controllers/ctrl_login.dart';
import '../../features/auth/presentation/controllers/ctrl_recover.dart';
import '../../features/auth/presentation/controllers/ctrl_register.dart';
import '../../features/auth/presentation/controllers/ctrl_verify_email.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/recover_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/session_home_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';

// Conserva el router durante la vida del contenedor.
final appRouterProvider = Provider<GoRouter>((ref) {
  // Descarta resultados anteriores después de cerrar la sesión.
  void resetAuthControllers() {
    ref.invalidate(loginControllerProvider);
    ref.invalidate(registerControllerProvider);
    ref.invalidate(verifyEmailControllerProvider);
    ref.invalidate(recoverControllerProvider);
  }

  final router = GoRouter(
    initialLocation: '/splash',

    // Elige el destino según el estado local de la sesión.
    redirect: (context, state) {
      final path = state.uri.path;

      if (path == '/splash') {
        return null;
      }

      final service = ref.read(authServiceProvider);

      if (!service.hasSession) {
        if (path == '/home' || path == '/verify-email') {
          return '/login';
        }

        return null;
      }

      if (!service.isEmailVerified) {
        if (path == '/home' || path == '/login' || path == '/register') {
          return '/verify-email';
        }

        return null;
      }

      if (path == '/login' || path == '/register' || path == '/verify-email') {
        return '/home';
      }

      return null;
    },

    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => SplashScreen(
          // La redirección decide el destino al terminar la presentación.
          onFinished: () {
            context.go('/login');
          },
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => NoTransitionPage(
          key: state.pageKey,
          child: LoginScreen(
            onSignUp: () {
              ref.invalidate(registerControllerProvider);
              ref.invalidate(verifyEmailControllerProvider);
              context.push('/register');
            },
            onRecover: () {
              ref.invalidate(recoverControllerProvider);
              context.push('/recover');
            },
          ),
        ),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => RegisterScreen(
          onRegistered: () {
            ref.invalidate(verifyEmailControllerProvider);
            context.go('/verify-email');
          },
        ),
      ),
      GoRoute(
        path: '/verify-email',
        builder: (context, state) => VerifyEmailScreen(
          onVerified: () {
            ref.invalidate(loginControllerProvider);
            context.go('/home');
          },
          onSignedOut: () {
            resetAuthControllers();
            context.go('/login');
          },
        ),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => SessionHomeScreen(
          onSignedOut: () {
            resetAuthControllers();
            context.go('/login');
          },
        ),
      ),
      GoRoute(
        path: '/recover',
        builder: (context, state) => RecoverScreen(
          onBackToLogin: () {
            ref.invalidate(loginControllerProvider);
            context.go('/login');
          },
        ),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
