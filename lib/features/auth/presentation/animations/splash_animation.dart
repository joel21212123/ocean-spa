// Controla el dibujo del logo y la presentación de Ocean.
import 'package:flutter/material.dart';

import '../../../../app/theme/ocean_theme.dart';
import '../painters/ocean_logo_painter.dart';

// Presenta el símbolo, el nombre y las frases antes del login.
class SplashAnimation extends StatefulWidget {
  // Recibe los textos y la acción que se ejecutará al terminar.
  const SplashAnimation({
    required this.name,
    required this.message,
    required this.description,
    required this.onFinished,
    super.key,
  });

  final Widget name;
  final Widget message;
  final Widget description;
  final VoidCallback onFinished;

  // Crea el estado que administra la presentación.
  @override
  State<SplashAnimation> createState() => _SplashAnimationState();
}

// Mantiene el tiempo de presentación separado de la autenticación.
class _SplashAnimationState extends State<SplashAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _started = false;
  bool _finished = false;

  // Prepara la secuencia de tres segundos y dos decimas.
  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..addStatusListener(_handleStatus);
  }

  // Inicia después del primer cuadro y respeta reducir movimiento.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final reduceMotion =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);

    if (reduceMotion) {
      _controller.stop();

      // Evita cambiar de ruta mientras se construye la pantalla.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _finish();
        }
      });

      return;
    }

    if (!_started && !_finished) {
      _started = true;

      // Permite mostrar el fondo antes de comenzar el trazado.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_finished) {
          _controller.forward();
        }
      });
    }
  }

  // Detecta el final de la presentación.
  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _finish();
    }
  }

  // Comunica la finalización una sola vez.
  void _finish() {
    if (!mounted || _finished) {
      return;
    }

    _finished = true;
    widget.onFinished();
  }

  // Calcula el avance de una etapa mediante sus tiempos en milisegundos.
  double _stage(double start, double end) {
    final elapsed = _controller.value * 6500;

    return ((elapsed - start) / (end - start)).clamp(0.0, 1.0).toDouble();
  }

  // Libera el controlador cuando se abandona la pantalla.
  @override
  void dispose() {
    _controller.removeStatusListener(_handleStatus);
    _controller.dispose();
    super.dispose();
  }

  // Compone la presentación sobre un fondo que ocupa toda la pantalla.
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      // Actualiza únicamente los efectos visuales de la presentación.
      builder: (context, child) {
        final drawing = _stage(150, 2600);
        final filling = Curves.easeInOut.transform(_stage(2600, 3200));
        final name = Curves.easeOutCubic.transform(_stage(3200, 3900));
        final message = Curves.easeOutCubic.transform(_stage(3900, 4500));
        final description = Curves.easeOutCubic.transform(_stage(4500, 5100));
        final exit = Curves.easeInOut.transform(_stage(5900, 6500));

        return SizedBox.expand(
          child: ColoredBox(
            color: Color.lerp(OceanTheme.plum, OceanTheme.surface, exit)!,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Opacity(
                      opacity: 1 - exit,
                      child: Transform.scale(
                        scale: 1 + 0.12 * exit,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              label: 'Símbolo de Ocean Beauty & Spa',
                              image: true,
                              child: RepaintBoundary(
                                child: SizedBox.square(
                                  dimension: 190,
                                  child: CustomPaint(
                                    key: const ValueKey('ocean_logo_drawing'),
                                    painter: OceanLogoPainter(
                                      drawProgress: drawing,
                                      fillProgress: filling,
                                      color: OceanTheme.pink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Opacity(
                              key: const ValueKey('splash_name_visibility'),
                              opacity: name,
                              child: Transform.translate(
                                offset: Offset(0, 14 * (1 - name)),
                                child: widget.name,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Opacity(
                              opacity: message,
                              child: Transform.translate(
                                offset: Offset(0, 12 * (1 - message)),
                                child: widget.message,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: description,
                              child: Transform.translate(
                                offset: Offset(0, 10 * (1 - description)),
                                child: widget.description,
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
          ),
        );
      },
    );
  }
}
