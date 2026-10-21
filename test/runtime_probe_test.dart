// Comprueba el ejecutor de Flutter sin cargar la aplicación.
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('El ejecutor completa una prueba mínima', () {
    expect(2 + 2, 4);
  });
}