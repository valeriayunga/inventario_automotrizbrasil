import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/descripcion.dart';

void main() {
  const texto = 'Retén de caja\n'
      '• Qué es: retén que sella el eje.\n'
      '• Medidas (85 x 105 mm):\n'
      '   ◦ 85 mm: diámetro interior\n'
      '   ◦ 105 mm: diámetro exterior\n'
      '• Dato útil: se pide por las medidas.';

  test('leer y volver a armar da el mismo texto', () {
    final d = leerDescripcion(texto)!;
    expect(d.titulo, 'Retén de caja');
    expect(d.datos[1].clave, 'Medidas (85 x 105 mm)');
    expect(d.datos[1].sub, hasLength(2));
    expect(armarDescripcion(d.titulo, d.datos), texto);
  });

  test('texto a mano no es lista; datos vacíos no se guardan', () {
    expect(leerDescripcion('Percha A2, al fondo'), isNull);
    expect(
        armarDescripcion('Filtro', [
          (clave: 'Para', valor: ' 1721 ', sub: <String>[]),
          (clave: 'Marca', valor: '', sub: <String>[' ']),
        ]),
        'Filtro\n• Para: 1721');
  });
}
