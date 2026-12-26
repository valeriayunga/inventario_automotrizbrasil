// Cálculos de Cotizaciones, Por cobrar y Resumen (sin pantallas, para poder probarlos).
// Igual que la web: web/src/carrito.js, pages/PorCobrar.jsx y marcas.js.

typedef Item
    = Map<String, dynamic>; // {codigo, nombre, cant, precio, descuento}

double totalItems(List<Item> items) =>
    (items.fold<num>(0, (s, i) => s + i['cant'] * i['precio']) * 100).round() /
    100;

// Suma o resta unidades a un repuesto de la cotización (nunca menos de 1).
List<Item> cambiarCant(List<Item> items, int indice, int delta) => [
      for (final (n, i) in items.indexed)
        n == indice && i['cant'] + delta >= 1
            ? {...i, 'cant': i['cant'] + delta}
            : i,
    ];

// Precio 1 o, con descuento, precio 3 (si no tiene precio 3, se queda el 1). El precio nunca se escribe a mano.
Item conDescuento(Item i, double precio1, double precio3, bool descuento) {
  final d = descuento && precio3 > 0;
  return {...i, 'descuento': d, 'precio': d ? precio3 : precio1};
}

// Movimiento del cuaderno de un cliente: un fiado (cargo) o un abono.
class Movimiento {
  final DateTime fecha;
  final String detalle;
  final double cargo;
  final double abono;
  const Movimiento(this.fecha, this.detalle, {this.cargo = 0, this.abono = 0});
}

const meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', //
  'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

// Agrupa por mes ("Diciembre 2026"), en orden de fecha.
Map<String, List<Movimiento>> porMes(List<Movimiento> m) {
  final r = <String, List<Movimiento>>{};
  for (final x in [...m]..sort((a, b) => a.fecha.compareTo(b.fecha))) {
    (r['${meses[x.fecha.month - 1]} ${x.fecha.year}'] ??= []).add(x);
  }
  return r;
}

// Marcas de carro de un repuesto: "Mercedes (todos)" cuenta como Mercedes; los modelos no se repiten.
List<String> marcasCarro(List<String> etiquetas) {
  final m = [
    for (final e in etiquetas)
      if (e.startsWith('carro:') &&
          !RegExp(r'^(Mercedes|VW|Scania) (?!\(todos\))').hasMatch(e.substring(6)))
        e.substring(6).replaceAll(' (todos)', ''),
  ];
  return m.isEmpty ? ['Sin marca'] : m;
}

// Cuántos hay de cada uno, de mayor a menor.
List<MapEntry<String, int>> contar(Iterable<String> nombres) {
  final n = <String, int>{};
  for (final x in nombres) {
    n[x] = (n[x] ?? 0) + 1;
  }
  return n.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}
