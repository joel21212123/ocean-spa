// Define el dibujo progresivo y el relleno del símbolo de Ocean.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

// Dibuja los contornos del logo según el avance de la presentación.
class OceanLogoPainter extends CustomPainter {
  // Recibe el avance del trazado, el relleno y el color del símbolo.
  OceanLogoPainter({
    required this.drawProgress,
    required this.fillProgress,
    required this.color,
  });

  final double drawProgress;
  final double fillProgress;
  final Color color;

  static final Path _shape = _createShape();
  static final List<ui.PathMetric> _metrics = _shape.computeMetrics().toList(
    growable: false,
  );
  static final double _totalLength = _measureLength();

  // Guarda los contornos vectorizados y los huecos internos del símbolo.
  static const List<String> _contours = [
    '160.6,8.1 167.9,8 177.6,9.1 185.2,11.6 190.5,14.8 193.6,18.2 195.2,21.3 195.8,25.2 195.1,29.5 195.9,31 207.2,43.5 228.3,62.9 235.4,71.8 239.6,78.8 243.5,87.6 246.4,97.5 247.8,107 248,115.2 247,123.5 245.2,130.5 241.3,139.9 236.3,148.4 224.2,162.8 216.3,175.7 210.1,182.7 203.1,189 193.6,195.4 183.7,200.3 173.4,203.9 162.5,206.1 150.6,206.9 139.2,206.2 126.1,203.4 116,199.7 104,193.3 95.1,186.7 87.1,179 78.9,168.5 74.8,169.1 70.7,170.8 63.9,176.3 65.5,171.3 69.8,165.7 75.7,161.2 83.2,157.5 67.4,157.9 56,161.1 51.9,163.8 49,167 46.6,174 43.6,169.8 42.8,165.1 43.7,160.8 47.2,155.1 51.9,150.6 58.9,146.5 72.5,142.2 64.5,141.5 57.7,142.2 50.9,144.6 45.9,147.9 46.6,145.5 49,142.2 53.6,138.8 58.9,136.8 80.1,134.8 91.7,131.1 97.8,127.2 102,122.8 105.4,117.7 107.2,112.1 97,119.6 84.5,124.8 74.6,126.6 56.4,127.1 49.9,129.2 46.2,131.5 42.6,135.2 39.3,141.8 39,148.2 36.9,147.2 32.3,141.4 30.7,133.4 32.5,125.5 37.3,118.3 44.1,112.3 50.9,108.2 80.4,95.9 62.2,98.5 50.3,101.6 42,104.8 35.6,108.4 28.9,114 25.5,118.1 22,125.1 21.4,121 22,115.2 24.2,109.9 28.6,104.5 27,104.9 22,108.2 16.9,114 14.4,119.1 12.8,126.6 10.3,122.2 8.6,116.5 8,109 8.8,103.1 10.5,98.1 13.2,93.4 16.3,89.6 21,85.8 27.8,93 36.5,97.6 47,98.8 56.9,96.9 47.2,96.5 38.7,94.1 31.1,89.8 25.3,84.1 20.8,76.5 19,69.5 19.7,61.7 22.6,54.9 28.2,49.5 27.1,59 29.7,67.6 32.3,71.2 36.1,74.5 40,76.6 45.5,78.2 39.6,72.2 37,65.2 37.7,59 41.8,54.2 42.2,60.6 45.7,67.9 52.5,73.4 59.5,75.7 66.7,75.7 74.4,73.3 80.3,69.1 86.5,61.6 95.8,65.4 105.3,67.5 116,68 124,66.9 130.4,63.9 134.7,60.1 117.2,62.4 107.3,62.2 98.9,60.9 89.8,57.6 85.9,54.7 83.9,50.8 84.8,47 88.8,43.8 90,47 92.3,50 99.1,53.9 108.6,55.4 122.8,55.5 137.2,54.2 152.4,51.4 167.3,47.3 178.8,42.6 186,38 189.3,34.5 177.6,39.7 164,44 150.4,47.1 137,49 122.2,49.8 107.4,49.1 98.9,46.9 94.1,42.9 93.7,38.6 96.6,33.7 102.1,28.5 112.3,22.1 123.4,16.9 136.8,12.3 151.6,9.1',
    '197.5,41.1 198.5,47 201.2,54.1 207.9,64.6 214.8,71.9 236.3,90.1 231.8,79 225.3,69.4',
    '193.4,42.1 183.9,51 168.4,60.6 164.5,67.6 175.4,65 184.6,65.1 188.5,66.4 192,68.6 193.5,70.9 193.4,73.2 187.2,70.7 181.7,69.6 174.9,69.2 163.1,70.1 155.9,79.7 148.3,87 138.6,93.5 127,98.5 130,104.5 132.5,107.1 135.7,108.8 134.2,128.2 135.1,146.5 138.4,160.1 143.9,171.3 136.2,169.6 130.2,165.8 125.2,159.3 122.2,151.4 117,156.9 107.9,162.2 100.7,164.7 88,167.3 92.3,173.5 98.5,180.2 106.1,186.3 115.4,191.9 128.1,197 138.6,199.3 152.4,200.2 165.2,198.9 178.6,195.2 189.9,189.8 200.4,182.3 207,174.8 207.6,169.8 206.5,167.7 204.5,166.2 200,165.2 185,165.1 180.5,163.2 175.9,159 175.8,175 175,176.8 173.2,178 171.7,136 162.7,132.2 155.1,127.2 149.5,120.5 147.7,115.4 158.6,124.5 165.2,128.2 171.6,130.7 178.4,132.2 182.9,132.3 187.7,131.1 190.3,128.8 191,127 190.7,124.9 189.5,123.4 186.1,121.6 185.6,118.9 193,119.2 194.7,117.9 195,116 193.6,115.2 185.4,114 183.3,112.7 182.6,111.1 189.7,110.3 195.1,108.7 195.1,111.7 195.9,111.4 197.5,109 195.5,106.4 195.9,103.7 197.7,102.2 202.5,100.6 203.7,98.7 198.1,89.9 196.2,84.7 196.4,79.8 198.8,71.4 195.2,56.5',
    '168.5,52.2 144,57.9 140.6,63.3 147.3,62.2 156.6,59.2 165.8,54.5 169.1,52.4',
    '157.4,64.8 147.5,69 137.9,70.9 132.5,81.4 128.1,79.4 126.1,79.7 124.3,81 122.9,84.3 123.2,89 133.9,86.5 144.2,80.8 152.7,72.6 157.5,65.8 158,64.8',
    '82.4,74.6 83.8,81.2 86.5,86 89.6,89.6 96,94.2 105.7,97.8 116.4,98.4 126.5,96.3 134.9,92.3 141.8,85.8 133.9,89.5 124.4,92.2 116.6,93 106.9,92.4 98.9,90.1 92.2,86.4 87.3,82.1',
    '214,77.2 219.7,85.6 223.5,93 226.6,101.4 228.9,111.9 229.7,120.4 229.5,130.3 225.8,149.9 232,141.8 236.9,132.1 240.1,120.6 240.2,111.5 237.5,102 232.6,93.6 224.9,85.3',
    '167.4,77.5 171.8,80.3 176.5,81.7 181.1,82 187.7,80.9 187.6,82.9 186.1,85.4 188.3,88 183.7,88.5 179.2,87.9 174.9,86.4 169.9,83.5 164.9,82.5 168,81',
    '125.2,108.1 122.4,114.6 117,123.5 111,130.6 104,136.7 98.9,139.8 92.5,142.2 68.6,147.7 63,150.5 58.8,154.4 72.3,151.5 94.1,149.4 100.9,147.2 107.5,143.5 114.8,137.1 121.3,127.8 125,117.7',
    '124.2,129 120.1,136.9 113.8,145.5 107.7,150.9 98.9,156.2 105.1,155.5 109.8,154 117.6,148.7 120.8,144.5 122.8,139.9 124.1,134.6',
  ];

  // Construye una sola vez la silueta y conserva sus espacios transparentes.
  static Path _createShape() {
    final path = Path()..fillType = PathFillType.evenOdd;

    for (final contour in _contours) {
      final points = contour.split(' ');

      for (var index = 0; index < points.length; index++) {
        final coordinates = points[index].split(',');
        final x = double.parse(coordinates[0]);
        final y = double.parse(coordinates[1]);

        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      path.close();
    }

    return path;
  }

  // Calcula la longitud total para repartir el avance entre los contornos.
  static double _measureLength() {
    var length = 0.0;

    for (final metric in _metrics) {
      length += metric.length;
    }

    return length;
  }

  // Ajusta el símbolo al espacio disponible y pinta el avance solicitado.
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }

    final draw = drawProgress.clamp(0.0, 1.0).toDouble();
    final fill = fillProgress.clamp(0.0, 1.0).toDouble();
    final scale = math.min(size.width / 256, size.height / 216);

    canvas.save();
    canvas.translate(
      (size.width - 256 * scale) / 2,
      (size.height - 216 * scale) / 2,
    );
    canvas.scale(scale);

    if (fill > 0) {
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: color.a * fill);

      canvas.drawPath(_shape, fillPaint);
    }

    if (draw > 0 && fill < 1) {
      final strokePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: color.a * (1 - fill));

      var remaining = _totalLength * draw;

      for (final metric in _metrics) {
        if (remaining <= 0) {
          break;
        }

        final visibleLength = math.min(remaining, metric.length);
        final visiblePath = metric.extractPath(0, visibleLength);
        canvas.drawPath(visiblePath, strokePaint);
        remaining -= visibleLength;
      }
    }

    canvas.restore();
  }

  // Redibuja únicamente cuando cambia el avance o el color.
  @override
  bool shouldRepaint(covariant OceanLogoPainter oldDelegate) {
    return drawProgress != oldDelegate.drawProgress ||
        fillProgress != oldDelegate.fillProgress ||
        color != oldDelegate.color;
  }
}
