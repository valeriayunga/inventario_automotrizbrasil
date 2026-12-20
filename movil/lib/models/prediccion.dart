// Qué hay que pedir. Igual que la web (web/src/prediccion.js), con los mismos casos de prueba.
typedef Fila = Map<String, dynamic>;

bool bajoMinimo(Fila p) =>
    (p['stock_minimo'] ?? 0) > 0 && p['stock'] < p['stock_minimo'];

// Bajo su mínimo, o (con ventas) que alcance para menos de 30 días según lo vendido en 90 días.
// Agrega porMes (unidades al mes) y alcanza (días), o null sin ventas. Lo más urgente primero.
List<Fila> quePedir(List<Fila> productos, List<Fila> ventas,
    {DateTime? hoy, bool conVentas = true}) {
  final ahora = hoy ?? DateTime.now();
  final n = <String, num>{};
  if (conVentas) {
    for (final v in ventas) {
      if (ahora.difference(DateTime.parse(v['fecha'])).inSeconds <=
          90 * 86400) {
        n[v['codigo']] = (n[v['codigo']] ?? 0) + v['cantidad'];
      }
    }
  }
  num urgencia(Fila p) {
    final a = p['alcanza'] as num? ?? double.infinity;
    final m = bajoMinimo(p)
        ? (p['stock'] < 0 ? 0 : p['stock']) / p['stock_minimo'] * 30
        : double.infinity;
    return a < m ? a : m;
  }

  return [
    for (final p in productos)
      {
        ...p,
        'porMes': n[p['codigo']] == null ? null : n[p['codigo']]! / 3,
        'alcanza': n[p['codigo']] == null
            ? null
            : (p['stock'] < 0 ? 0 : p['stock']) / (n[p['codigo']]! / 90),
      }
  ]
      .where(
          (p) => bajoMinimo(p) || (p['alcanza'] != null && p['alcanza'] < 30))
      .toList()
    ..sort((a, b) => urgencia(a).compareTo(urgencia(b)));
}
