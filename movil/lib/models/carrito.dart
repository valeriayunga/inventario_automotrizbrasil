import 'package:flutter/foundation.dart';
import 'producto.dart';

// Igual que web/src/carrito.js: no toca el stock; solo se puede guardar como cotización.
class ItemCarrito {
  final Producto producto;
  final int cant;
  final bool descuento;

  const ItemCarrito(this.producto, this.cant, this.descuento);
}

// Carrito compartido por toda la app; se pierde al cerrarla.
final carrito = ValueNotifier<List<ItemCarrito>>([]);

// Suma o resta unidades; con 0 unidades el producto sale del carrito.
// descuento solo cuenta cuando el producto entra nuevo.
List<ItemCarrito> cambiar(List<ItemCarrito> c, Producto p, int delta,
    {bool descuento = false}) {
  if (!c.any((i) => i.producto.codigo == p.codigo)) {
    return delta <= 0 ? c : [...c, ItemCarrito(p, delta, descuento)];
  }
  return [
    for (final i in c)
      if (i.producto.codigo != p.codigo)
        i
      else if (i.cant + delta > 0)
        ItemCarrito(i.producto, i.cant + delta, i.descuento),
  ];
}

// Prende o apaga el descuento de un solo producto.
List<ItemCarrito> alternarDescuento(List<ItemCarrito> c, String codigo) => [
      for (final i in c)
        i.producto.codigo == codigo
            ? ItemCarrito(i.producto, i.cant, !i.descuento)
            : i,
    ];

bool tieneDescuento(Producto p) => p.precio3 > 0;

// Con descuento se usa precio 3; si el producto no tiene (0), se queda el precio normal.
double precio(ItemCarrito i) => i.descuento && tieneDescuento(i.producto)
    ? i.producto.precio3
    : i.producto.precio1;

double total(List<ItemCarrito> c) =>
    c.fold(0, (s, i) => s + precio(i) * i.cant);

int unidades(List<ItemCarrito> c) => c.fold(0, (s, i) => s + i.cant);

// Fila para la tabla cotizaciones (supabase/cotizaciones.sql), igual que aCotizacion() de la web.
Map<String, Object> aCotizacion(String cliente, List<ItemCarrito> c) => {
      'cliente': cliente.trim(),
      'items': [
        for (final i in c)
          {
            'codigo': i.producto.codigo,
            'nombre': i.producto.nombre,
            'cant': i.cant,
            'precio': precio(i),
            'descuento': i.descuento && tieneDescuento(i.producto),
          }
      ],
      'total': (total(c) * 100).round() / 100,
    };

// Filas para la tabla fiados (supabase/fiados.sql): un repuesto por fila, con su precio de hoy.
List<Map<String, Object>> aFiados(String cliente, List<ItemCarrito> c) => [
      for (final i in c)
        {
          'cliente': cliente.trim(),
          'codigo': i.producto.codigo,
          'cantidad': i.cant,
          'precio': precio(i),
        }
    ];

// Lo escrito debe ser un cliente de la lista: por nombre exacto (sin importar mayúsculas)
// o por su cédula/RUC. Igual que elegirCliente() de la web.
Map<String, dynamic>? elegirCliente(
    List<Map<String, dynamic>> lista, String texto) {
  final t = texto.trim().toLowerCase();
  for (final c in lista) {
    if ((c['nombre'] as String).toLowerCase() == t || c['ruc'] == t) return c;
  }
  return null;
}
