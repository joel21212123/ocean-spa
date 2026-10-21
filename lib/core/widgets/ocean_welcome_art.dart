import 'package:flutter/material.dart';

// Composicion local: no descarga imagenes ni inicia consultas antes del acceso.
class OceanWelcomeArt extends StatelessWidget {
  const OceanWelcomeArt({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: MediaQuery.withNoTextScaling(
      child: RepaintBoundary(
        child: SizedBox(
          height: 300,
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 270,
                    height: 270,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0xFFFFDFEA), Color(0xFFFFF8FB)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: width * .03,
                    top: 34,
                    child: Transform.rotate(
                      angle: -.15,
                      child: _tile(
                        'Tu estilo',
                        Icons.content_cut_rounded,
                        const Color(0xFFEEE6F4),
                        124,
                        174,
                      ),
                    ),
                  ),
                  Positioned(
                    right: width * .02,
                    top: 73,
                    child: Transform.rotate(
                      angle: .16,
                      child: _tile(
                        'Tu cuidado',
                        Icons.spa_outlined,
                        const Color(0xFFF5E5D9),
                        126,
                        174,
                      ),
                    ),
                  ),
                  Transform.rotate(
                    angle: -.045,
                    child: Container(
                      width: 164,
                      height: 232,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: const Color(0xFFF0E6ED)),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x182B1029),
                            blurRadius: 30,
                            offset: Offset(0, 18),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Image.asset(
                            'assets/images/ocean_symbol.png',
                            width: 76,
                            height: 76,
                            color: const Color(0xFF2B1029),
                            colorBlendMode: BlendMode.srcIn,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'OCEAN',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 25,
                              letterSpacing: 3,
                              color: Color(0xFF2B1029),
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'BEAUTY & SPA',
                            style: TextStyle(fontSize: 9, letterSpacing: 2),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            width: 70,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEACBD9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2B1029),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.favorite_border,
                            size: 16,
                            color: Color(0xFFFFE1EB),
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Un momento para ti',
                            style: TextStyle(color: Colors.white, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  Widget _tile(
    String text,
    IconData icon,
    Color color,
    double width,
    double height,
  ) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white, width: 3),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 42, color: const Color(0xFF76546F)),
        const SizedBox(height: 18),
        Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF76546F),
          ),
        ),
      ],
    ),
  );
}
