import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/carrito.dart';
import 'package:inventario_app/models/producto.dart';

Producto prod(String codigo, double p1, double p3) => Producto(
    codigo: codigo, nombre: codigo, stock: 1, precio1: p1, precio3: p3);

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
    expect(precio(c[1]),
        3.5); // la bujía no tiene descuento: se queda el precio normal
    expect(total(c), 19.5);
    expect(unidades(c), 3);
  });

  test('agregar desde la ficha con descuento ya activado', () {
    final c = cambiar([], filtro, 1, descuento: true);
    expect(precio(c.single), 8);
  });

  test('la cotización guarda el precio usado y el total', () {
    final c = cambiar(cambiar([], filtro, 2, descuento: true), bujia, 3);
    final f = aCotizacion('  Taller Luis ', c);
    expect(f['cliente'], 'Taller Luis');
    expect(f['total'], 26.5);
    expect((f['items'] as List).first, {
      'codigo': 'A1',
      'nombre': 'A1',
      'cant': 2,
      'precio': 8.0,
      'descuento': true
    });
    expect(aFiados(' Taller Luis ', c).first, {
      'cliente': 'Taller Luis',
      'codigo': 'A1',
      'cantidad': 2,
      'precio': 8.0
    });
  });

  test('solo se guarda un cliente de la lista, por nombre o cédula', () {
    final lista = [
      {'nombre': 'JUAN PEREZ', 'ruc': '1100606365001', 'ciudad': 'Loja'}
    ];
    expect(elegirCliente(lista, ' juan perez ')?['nombre'], 'JUAN PEREZ');
    expect(elegirCliente(lista, '1100606365001')?['nombre'], 'JUAN PEREZ');
    expect(elegirCliente(lista, 'Juan'), isNull);
  });

  test('buscar clientes por nombre y apellido en cualquier orden', () {
    final gente = [
      {'nombre': 'PEREZ LOPEZ JUAN CARLOS', 'ruc': '1100606365001'},
      {'nombre': 'JUANES  PEREZ ANA'},
      {'nombre': 'LOPEZ MARIA', 'apodo': 'La Mary'},
    ];
    nombres(String t) =>
        [for (final c in buscarClientes(gente, t)) c['nombre']];
    expect(nombres('juan perez'),
        ['JUANES  PEREZ ANA', 'PEREZ LOPEZ JUAN CARLOS']);
    expect(nombres('carlos  pérez'), ['PEREZ LOPEZ JUAN CARLOS']);
    expect(nombres('lopez'), ['LOPEZ MARIA', 'PEREZ LOPEZ JUAN CARLOS']);
    expect(nombres('mary'), ['LOPEZ MARIA']);
    expect(nombres('1100606'), ['PEREZ LOPEZ JUAN CARLOS']);
    expect(nombres('  '), isEmpty);
  });

  test('buscar clientes por el teléfono copiado del WhatsApp', () {
    final gente = [
      {'nombre': 'PEREZ JUAN', 'telefono': '0997789144'},
      {'nombre': 'LOJA ANA', 'telefono': '2571234'},
    ];
    nombres(String t) =>
        [for (final c in buscarClientes(gente, t)) c['nombre']];
    expect(nombres('+593 99 778 9144'), ['PEREZ JUAN']);
    expect(nombres('\u202a+593\u00a099 778 9144\u202c'), ['PEREZ JUAN']);
    expect(nombres('+593 7 257 1234'), ['LOJA ANA']);
    expect(mismoTelefono('0997789144', '0997789145'), isFalse);
    expect(mismoTelefono('12345', '12345'), isFalse);
  });
}
