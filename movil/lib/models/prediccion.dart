// Sugerencias de pedido. Igual que la web (web/src/prediccion.js), con los mismos casos de prueba.
typedef Fila = Map<String, dynamic>;

bool bajoMinimo(Fila p) =>
    (p['stock_minimo'] ?? 0) > 0 && p['stock'] < p['stock_minimo'];

// "2026-12" + n meses -> "2027-01" (n puede ser negativo).
String otroMes(String mes, int n) {
  final d = DateTime(
      int.parse(mes.substring(0, 4)), int.parse(mes.substring(5, 7)) + n);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

const caro =
    100; // desde este precio de venta, solo se sugiere tener 1 (poco capital)

// Se necesita lo que más se vendió en el mes o el anterior (o el mínimo); pedir = eso menos lo que hay.
// Agrega antes, ahora, pedir y caro.
List<Fila> sugerirPedido(List<Fila> productos, List<Fila> ventas, String mes) {
  final antes = otroMes(mes, -1);
  final n = <String, List<num>>{}; // codigo -> [antes, ahora]
  for (final v in ventas) {
    final m = (v['fecha'] as String).substring(0, 7);
    if (m == mes || m == antes) {
      (n[v['codigo']] ??= [0, 0])[m == mes ? 1 : 0] += v['cantidad'] as num;
    }
  }
  return [
    for (final p in productos)
      if (_pedir(p, n[p['codigo']] ?? const [0, 0]) case final pedir
          when pedir > 0)
        {
          ...p,
          'antes': (n[p['codigo']] ?? const [0, 0])[0],
          'ahora': (n[p['codigo']] ?? const [0, 0])[1],
          'pedir': pedir,
          'caro': (p['precio_1'] as num? ?? 0) >= caro,
        }
  ];
}

num _pedir(Fila p, List<num> v) {
  final hay = (p['stock'] as num) < 0 ? 0 : p['stock'] as num;
  var necesita = [v[0], v[1], p['stock_minimo'] as num? ?? 0]
      .reduce((a, b) => a > b ? a : b);
  if ((p['precio_1'] as num? ?? 0) >= caro && necesita > 1) necesita = 1;
  return necesita - hay;
}
