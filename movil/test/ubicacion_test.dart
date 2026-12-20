import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/ubicacion.dart';

void main() {
  test('texto de la ubicación', () {
    expect(textoUbicacion('M1-1-A'), 'Estante 1 (del medio) · Nivel 1 · Atrás');
    expect(textoUbicacion('B2-6'), 'Estante 11 (cuarto del fondo) · Nivel 6');
    expect(textoUbicacion('CO'), 'Pared de colgantes');
    expect(textoUbicacion(null), null);
    expect(textoUbicacion('Z9'), 'Z9');
  });

  test('separar y juntar, ids únicos y sin guion (como la web)', () {
    final (l, n, lado) = separar('M3-4-A');
    expect((l?.id, n, lado), ('M3', 4, 'A'));
    expect(juntar('M3', 4, 'A'), 'M3-4-A');
    expect(juntar('HO', null, 'A'), 'HO');
    expect(lugares.length, 23);
    expect(lugares.map((l) => l.id).toSet().length, lugares.length);
    expect(lugares.any((l) => l.id.contains('-')), isFalse);
  });
}
