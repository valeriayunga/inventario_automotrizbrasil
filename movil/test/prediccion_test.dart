import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/prediccion.dart';

// Mismos casos que web/src/prediccion.test.js.
void main() {
  test(
      'sugerencia de pedido: lo vendido en el mes o el anterior, menos lo que hay; caros solo 1',
      () {
    final productos = [
      {'codigo': 'A', 'stock': 2, 'precio_1': 10}, // vendió 5 en dic: pedir 3
      {'codigo': 'B', 'stock': 9, 'precio_1': 10}, // alcanza
      {
        'codigo': 'C',
        'stock': -1,
        'precio_1': 10
      }, // 4 en nov y 1 en dic: pedir 4
      {'codigo': 'D', 'stock': 0, 'precio_1': 500}, // caro: solo 1
      {'codigo': 'E', 'stock': 1, 'precio_1': 500}, // caro y ya hay 1
      {
        'codigo': 'F',
        'stock': 4,
        'stock_minimo': 10,
        'precio_1': 10
      }, // bajo el mínimo: pedir 6
      {'codigo': 'G', 'stock': 0, 'precio_1': 10}, // solo vendió en octubre
    ];
    final ventas = [
      for (final (c, n, f) in [
        ('A', 5, '2026-12-03'),
        ('B', 9, '2026-12-03'),
        ('C', 4, '2026-11-20'),
        ('C', 1, '2026-12-01'),
        ('D', 3, '2026-12-02'),
        ('E', 2, '2026-12-02'),
        ('G', 7, '2026-10-02'),
      ])
        {'codigo': c, 'cantidad': n, 'fecha': f}
    ];
    final r = {
      for (final p in sugerirPedido(productos, ventas, '2026-12'))
        p['codigo']: p['pedir']
    };
    expect(r, {'A': 3, 'C': 4, 'D': 1, 'F': 6});
    expect(otroMes('2027-01', -1), '2026-12');
    expect(otroMes('2026-12', 1), '2027-01');
    expect(bajoMinimo({'stock': 0, 'stock_minimo': 1}), isTrue);
    expect(bajoMinimo({'stock': 0, 'stock_minimo': null}), isFalse);
  });
}
