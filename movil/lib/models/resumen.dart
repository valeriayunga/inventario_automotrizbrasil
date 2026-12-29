// Cálculos del Resumen, igual que el Dashboard de la web (web/src/pages/Dashboard.jsx).
import 'cuentas.dart' show marcasCarro, meses;

const _mes = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov',
  'dic' //
];

class Barra {
  final DateTime desde;
  final String nombre; // debajo de la barra
  final String largo; // al tocarla
  double total = 0;
  int unidades = 0;
  final marca =
      List<double>.filled(marcasVenta.length, 0); // dinero de cada marca
  final ventas = <Map<String, dynamic>>[];
  Barra(this.desde, this.nombre, this.largo);
}

// Marcas de la gráfica y del pedido, en orden fijo (como la web). Lo demás va a "Otras / sin marca".
const marcasVenta = ['Mercedes', 'Scania', 'VW', 'Hino', 'Otras / sin marca'];
const otras = 4;
List<int> marcaIndices(List<String> etiquetas) => {
      for (final m in marcasCarro(etiquetas))
        marcasVenta.contains(m) ? marcasVenta.indexOf(m) : otras
    }.toList();

const _diaSemana = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

// Barras de ventas como la web: 'semana' (lunes a domingo), 'mes' (un día por barra) o 'anio' (12 meses),
// del periodo donde cae elegido. marcasDe: codigo -> índices de marcasVenta (un repuesto de 2 marcas reparte la venta).
List<Barra> barrasVentas(
    String modo, DateTime elegido, List<Map<String, dynamic>> ventas,
    {Map<String, List<int>> marcasDe = const {}}) {
  final e = elegido;
  final barras = switch (modo) {
    'anio' => [
        for (var m = 1; m <= 12; m++)
          Barra(DateTime(e.year, m), _mes[m - 1], '${meses[m - 1]} ${e.year}')
      ],
    'mes' => [
        for (var d = 1; d <= DateTime(e.year, e.month + 1, 0).day; d++)
          Barra(DateTime(e.year, e.month, d), '$d',
              '${_diaSemana[DateTime(e.year, e.month, d).weekday - 1]} ${fechaCorta(DateTime(e.year, e.month, d))}')
      ],
    _ => [
        for (var i = 0; i < 7; i++)
          if (DateTime(e.year, e.month, e.day - (e.weekday - 1) + i)
              case final d)
            Barra(d, '${_diaSemana[i]} ${d.day}',
                '${_diaSemana[i]} ${fechaCorta(d)}')
      ],
  };
  bool cae(Barra b, DateTime f) => modo == 'anio'
      ? f.year == b.desde.year && f.month == b.desde.month
      : f.year == b.desde.year &&
          f.month == b.desde.month &&
          f.day == b.desde.day;
  for (final v in ventas) {
    final f = DateTime.parse(v['fecha']).toLocal();
    final b = barras.where((b) => cae(b, f)).firstOrNull;
    if (b == null) continue;
    final valor = v['cantidad'] * v['precio'],
        ms = marcasDe[v['codigo']] ?? const [otras];
    b.total += valor;
    b.unidades += v['cantidad'] as int;
    b.ventas.add(v);
    for (final m in ms) {
      b.marca[m] += valor / ms.length;
    }
  }
  return barras;
}

// "9 de febrero", como en la web.
String fechaCorta(DateTime d) =>
    '${d.day} de ${meses[d.month - 1].toLowerCase()}';
