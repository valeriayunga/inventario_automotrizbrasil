import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/resumen.dart';

void main() {
  final hoy = DateTime(2026, 12, 20); // domingo
  final ventas = [
    {'fecha': '2026-12-15T12:00:00', 'cantidad': 2, 'precio': 10},
    {'fecha': '2026-12-11T12:00:00', 'cantidad': 1, 'precio': 5},
    {'fecha': '2025-01-01T12:00:00', 'cantidad': 9, 'precio': 9}, // muy vieja
  ];

  test('por mes: 12 barras, diciembre al final', () {
    final b = barrasVentas('mes', ventas, hoy: hoy);
    expect(b.length, 12);
    expect(b.first.nombre, 'ene 26');
    expect(b.last.nombre, 'dic 26');
    expect(b.last.total, 25);
    expect(b.last.unidades, 3);
  });

  test('por semana: empiezan el lunes', () {
    final b = barrasVentas('semana', ventas, hoy: hoy);
    expect(b.last.nombre, '14 dic');
    expect(b.last.total, 20);
    expect(b[10].nombre, '7 dic');
    expect(b[10].total, 5);
  });

  test('por día: 14 días hasta hoy', () {
    final b = barrasVentas('dia', ventas, hoy: hoy);
    expect(b.length, 14);
    expect(b.last.nombre, '20 dic');
    expect(b.firstWhere((x) => x.nombre == '15 dic').total, 20);
  });

  test('fecha corta', () {
    expect(fechaCorta(DateTime(2027, 2, 9)), '9 de febrero');
  });
}
