import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/carrito.dart';
import 'package:inventario_app/models/producto.dart';

Producto prod(String codigo, double p1, double p3) =>
    Producto(codigo: codigo, nombre: codigo, stock: 1, precio1: p1, precio3: p3);

void main() {
  final filtro = prod('A1', 10, 8);
  final bujia = prod('B2', 3.5, 0);

  test('sumar, restar y sacar del carrito', () {
    var c = cambiar([], filtro, 1);
    c = cambiar(c, filtro, 2);
    expect(c.single.cant, 3);
    expect(cambiar(c, filtro, -3), isEmpty);
    expect(cambiar([], filtro, -1), isEmpty);
  });

  test('descuento solo en los productos marcados', () {
    var c = cambiar(cambiar([], filtro, 2), bujia, 1);
    expect(total(c), 23.5);
    c = alternarDescuento(c, 'A1');
    expect(precio(c[0]), 8);
    c = alternarDescuento(c, 'B2');
    expect(precio(c[1]), 3.5); // la bujía no tiene descuento: se queda el precio normal
    expect(total(c), 19.5);
    expect(unidades(c), 3);
  });

  test('agregar desde la ficha con descuento ya activado', () {
    final c = cambiar([], filtro, 1, descuento: true);
    expect(precio(c.single), 8);
  });
}
