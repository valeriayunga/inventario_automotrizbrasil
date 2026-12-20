import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/prediccion.dart';

// Mismos casos que web/src/prediccion.test.js.
void main() {
  test('qué pedir: lo que se acaba en menos de 30 días', () {
    final hoy = DateTime.utc(2027, 6, 1);
    String hace(int d) => hoy.subtract(Duration(days: d)).toIso8601String();
    final productos = [
      {'codigo': 'A', 'stock': 2},
      {'codigo': 'B', 'stock': 100},
      {'codigo': 'C', 'stock': 0},
      {'codigo': 'D', 'stock': 1},
    ];
    final ventas = [
      {'codigo': 'A', 'cantidad': 9, 'fecha': hace(10)},
      {'codigo': 'B', 'cantidad': 9, 'fecha': hace(10)},
      {'codigo': 'C', 'cantidad': 3, 'fecha': hace(5)},
      {'codigo': 'D', 'cantidad': 50, 'fecha': hace(200)},
    ];
    final r = quePedir(productos, ventas, hoy: hoy);
    expect(r.map((p) => p['codigo']), ['C', 'A']);
    expect((r[1]['alcanza'] as num).round(), 20);
    expect(r[1]['porMes'], 3);
  });

  test('qué pedir: bajo el mínimo, aunque no haya ventas', () {
    final productos = [
      {'codigo': 'F', 'stock': 4, 'stock_minimo': 10},
      {'codigo': 'G', 'stock': 2, 'stock_minimo': 2},
      {'codigo': 'H', 'stock': 1},
    ];
    expect(quePedir(productos, [], conVentas: false).map((p) => p['codigo']),
        ['F']);
    expect(bajoMinimo({'stock': 0, 'stock_minimo': 1}), isTrue);
    expect(bajoMinimo({'stock': 0, 'stock_minimo': null}), isFalse);
  });
}
