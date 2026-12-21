// Cálculos del Resumen, igual que el Dashboard de la web (web/src/pages/Dashboard.jsx).
import 'cuentas.dart' show meses;

const _mes = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov',
  'dic' //
];

class Barra {
  final DateTime desde;
  final String nombre;
  double total = 0;
  int unidades = 0;
  Barra(this.desde, this.nombre);
}

// Barras de ventas: 'mes' (12), 'semana' (12, desde el lunes) o 'dia' (14); la última es la actual.
List<Barra> barrasVentas(String periodo, List<Map<String, dynamic>> ventas,
    {DateTime? hoy}) {
  final h = hoy ?? DateTime.now();
  final (n, inicio) = switch (periodo) {
    'semana' => (
        12,
        (int i) =>
            DateTime(h.year, h.month, h.day - (h.weekday - 1) - 7 * (11 - i))
      ),
    'dia' => (14, (int i) => DateTime(h.year, h.month, h.day - 13 + i)),
    _ => (12, (int i) => DateTime(h.year, h.month - 11 + i)),
  };
  final barras = [
    for (var i = 0; i < n; i++)
      Barra(
          inicio(i),
          periodo == 'mes'
              ? '${_mes[inicio(i).month - 1]} ${inicio(i).year % 100}'
              : '${inicio(i).day} ${_mes[inicio(i).month - 1]}')
  ];
  for (final v in ventas) {
    final f = DateTime.parse(v['fecha']).toLocal();
    for (var i = n - 1; i >= 0; i--) {
      if (!f.isBefore(barras[i].desde)) {
        barras[i].total += v['cantidad'] * v['precio'];
        barras[i].unidades += v['cantidad'] as int;
        break;
      }
    }
  }
  return barras;
}

// "9 de febrero", como en la web.
String fechaCorta(DateTime d) =>
    '${d.day} de ${meses[d.month - 1].toLowerCase()}';
