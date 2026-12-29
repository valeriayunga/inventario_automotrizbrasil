import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/resumen.dart';

void main() {
  final dia = DateTime(2026, 12, 17); // jueves
  final ventas = [
    {'fecha': '2026-12-15T12:00:00', 'cantidad': 2, 'precio': 10},
    {'fecha': '2026-12-11T12:00:00', 'cantidad': 1, 'precio': 5},
    {'fecha': '2025-12-15T12:00:00', 'cantidad': 9, 'precio': 9}, // otro año
  ];

  test('por semana: lunes a domingo de la semana elegida', () {
    final b = barrasVentas('semana', dia, ventas);
    expect(b.map((x) => x.nombre).toList(),
        ['lun 14', 'mar 15', 'mié 16', 'jue 17', 'vie 18', 'sáb 19', 'dom 20']);
    expect(b[1].total, 20);
    expect(b[1].largo, 'mar 15 de diciembre');
  });

  test('por mes: un día por barra', () {
    final b = barrasVentas('mes', dia, ventas);
    expect(b.length, 31);
    expect(b[10].total, 5);
    expect(b[14].unidades, 2);
  });

  test('por año: 12 meses del año elegido', () {
    final b = barrasVentas('anio', dia, ventas);
    expect(b.length, 12);
    expect(b.last.nombre, 'dic');
    expect(b.last.total, 25);
  });

  test('por marca: reparte la venta entre las marcas del repuesto', () {
    final v = [
      {
        'fecha': '2026-12-15T12:00:00',
        'codigo': 'A',
        'cantidad': 2,
        'precio': 10
      },
      {
        'fecha': '2026-12-15T12:00:00',
        'codigo': 'B',
        'cantidad': 1,
        'precio': 6
      },
    ];
    final b = barrasVentas('anio', dia, v, marcasDe: {
      'A': [1],
      'B': [0, 3]
    });
    expect(b.last.marca, [3, 20, 0, 3, 0]);
    expect(
        marcaIndices(
            ['carro:Scania (todos)', 'carro:Scania K380', 'carro:Isuzu']),
        [1, otras]);
  });

  test('fecha corta', () {
    expect(fechaCorta(DateTime(2027, 2, 9)), '9 de febrero');
  });
}
