import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/cuentas.dart';

void main() {
  final items = <Item>[
    {'codigo': 'A', 'nombre': 'A', 'cant': 2, 'precio': 10.0},
    {'codigo': 'B', 'nombre': 'B', 'cant': 1, 'precio': 3.35},
  ];

  test('cantidad y total de la cotización', () {
    expect(totalItems(items), 23.35);
    expect(cambiarCant(items, 0, 1)[0]['cant'], 3);
    expect(cambiarCant(items, 1, -1)[1]['cant'], 1); // nunca menos de 1
  });

  test('descuento usa precio 3, sin precio 3 se queda el 1', () {
    expect(conDescuento(items[0], 10, 8, true)['precio'], 8);
    expect(
        conDescuento(items[0], 10, 0, true), containsPair('descuento', false));
    expect(conDescuento(items[0], 10, 8, false)['precio'], 10);
  });

  test('cuaderno agrupado por mes en orden', () {
    final g = porMes([
      Movimiento(DateTime(2026, 12, 3), 'b', abono: 5),
      Movimiento(DateTime(2026, 11, 20), 'a', cargo: 10),
    ]);
    expect(g.keys, ['Noviembre 2026', 'Diciembre 2026']);
  });

  test('marcas de carro como en la web', () {
    expect(
        marcasCarro(
            ['carro:Mercedes 1721', 'carro:Mercedes (todos)', 'carro:Hino']),
        ['Mercedes', 'Hino']);
    expect(marcasCarro(['carro:Scania K380', 'carro:Scania (todos)']), ['Scania']);
    expect(marcasCarro(['marca:Bosch']), ['Sin marca']);
    expect(contar(['a', 'b', 'b']).first.key, 'b');
  });
}
