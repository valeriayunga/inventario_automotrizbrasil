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

// Minúsculas y sin tildes, como simple() de la web.
String _simple(String? t) {
  var s = (t ?? '').toLowerCase();
  const tildes = {
    'á': 'a',
    'é': 'e',
    'í': 'i',
    'ó': 'o',
    'ú': 'u',
    'ü': 'u',
    'ñ': 'n'
  };
  tildes.forEach((k, v) => s = s.replaceAll(k, v));
  return s.replaceAll(RegExp(r'\s+'), ' ');
}

// Mismo teléfono aunque uno venga del WhatsApp (+593 99 778 9144) y el otro del sistema
// (0997789144): se comparan los últimos dígitos (hasta 8). Igual que en la web.
String _digitos(String? t) => (t ?? '').replaceAll(RegExp(r'\D'), '');
bool mismoTelefono(String? a, String? b) {
  final x = _digitos(a), y = _digitos(b);
  final k = [8, x.length, y.length].reduce((m, n) => m < n ? m : n);
  return k >= 6 && x.substring(x.length - k) == y.substring(y.length - k);
}

// Igual que buscarClientes() de la web (también busca por teléfono): cada palabra se busca por separado y en cualquier orden
// ("juan perez" encuentra a "PEREZ LOPEZ JUAN"). Primero los que empiezan con lo escrito,
// luego los que tienen palabras que empiezan así, al final los que solo lo contienen.
List<Map<String, dynamic>> buscarClientes(
    List<Map<String, dynamic>> lista, String texto,
    [int max = 30]) {
  final t = _simple(texto).trim();
  if (t.isEmpty) return [];
  final palabras = t.split(' ');
  // WhatsApp pega el número con signos invisibles alrededor: basta con que no tenga letras.
  final telefono =
      !RegExp(r'\p{L}', unicode: true).hasMatch(t) && _digitos(t).length >= 7;
  int puesto(Map<String, dynamic> c) {
    if (telefono && mismoTelefono(t, c['telefono'])) return 0;
    final n = _simple('${c['nombre']} ${c['apodo'] ?? ''} ${c['ruc'] ?? ''}');
    if (!palabras.every(n.contains)) return -1;
    if (n.startsWith(t) || _simple(c['apodo']).startsWith(t)) return 0;
    final partes = n.split(' ');
    return palabras.every((p) => partes.any((x) => x.startsWith(p))) ? 1 : 2;
  }

  final r = [
    for (final c in lista)
      if (puesto(c) case final p when p >= 0) (p, c)
  ]..sort((a, b) => a.$1 != b.$1
      ? a.$1 - b.$1
      : (a.$2['nombre'] as String).compareTo(b.$2['nombre']));
  return [for (final (_, c) in r.take(max)) c];
}
