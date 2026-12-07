import 'package:flutter/material.dart';

/// Entrada de Ocean para navegador: revelado breve y escalonado.
/// No conoce Firebase, rutas, formularios ni datos de los usuarios.
class OceanWebEntrance extends StatelessWidget {
  const OceanWebEntrance({
    required this.child,
    this.delayFraction = 0,
    this.fromOffset = const Offset(0, 22),
    super.key,
  }) : assert(delayFraction >= 0 && delayFraction < 1);

  static const duration = Duration(milliseconds: 850);

  final Widget child;
  final double delayFraction;
  final Offset fromOffset;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.linear,
      child: child,
      builder: (context, time, content) {
        final local = ((time - delayFraction) / (1 - delayFraction))
            .clamp(0.0, 1.0).toDouble();
        final eased = Curves.easeOutCubic.transform(local);
        return Opacity(
          opacity: .18 + .82 * eased,
          child: Transform.translate(
            offset: fromOffset * (1 - eased),
            child: content,
          ),
        );
      },
    );
  }
}
