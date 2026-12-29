import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart' show marcasCarro, meses;
import '../models/filtros.dart';
import '../models/prediccion.dart';
import '../models/resumen.dart';

// "Qué pedir": se abre desde el aviso del Resumen. Igual que el Dashboard de la web: Sugerencias de pedido
// (mes, marca con Scania e Hino primero, tipos plegables) y la tabla de Tipos que faltan de Scania e Hino.
const _gris = Color(0xFF64748B);
// Colores de cada marca (los mismos de la web, paleta revisada para daltonismo): Mercedes, Scania, VW, Hino, otras.
const colorMarca = [
  Color(0xFF257DE0),
  Color(0xFFF47230),
  Color(0xFF00B894),
  Color(0xFFF2A600),
  Color(0xFFA1A1AA)
];
const _prioridad = [1, 3, 2, 0, otras]; // Scania, Hino, VW, Mercedes, Otras
String tipoDe(Map<String, dynamic> p) =>
    deGrupo(List<String>.from(p['etiquetas'] ?? const []), 'tipo')
        .firstOrNull ??
    'Sin tipo';
List<int> marcasDe(Map<String, dynamic> p) =>
    marcaIndices(List<String>.from(p['etiquetas'] ?? const []));

class QuePedirPage extends StatefulWidget {
  final List<Map<String, dynamic>> productos,
      ventas; // con los filtros del Resumen
  final List<Map<String, dynamic>> todosProductos,
      todasVentas; // para los tipos que faltan
  final String mes; // "2026-12": el de la última venta
  const QuePedirPage(
      {super.key,
      required this.productos,
      required this.ventas,
      required this.todosProductos,
      required this.todasVentas,
      required this.mes});

  @override
  State<QuePedirPage> createState() => _QuePedirPageState();
}

class _QuePedirPageState extends State<QuePedirPage> {
  late String _mes = widget.mes;
  int? _marca; // índice de marcasVenta; null = todas

  String _nombreMes(String m) =>
      '${meses[int.parse(m.substring(5)) - 1]} ${m.substring(0, 4)}';
  String _corto(String m) =>
      meses[int.parse(m.substring(5)) - 1].substring(0, 3).toLowerCase();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Qué pedir'), centerTitle: false),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          ..._sugerencias(),
          const SizedBox(height: 24),
          ..._faltan()
        ]),
      );

  // Igual que SugerenciasPedido del Dashboard web.
  List<Widget> _sugerencias() {
    final todas = sugerirPedido(widget.productos, widget.ventas, _mes);
    int orden(Map<String, dynamic> p) =>
        marcasDe(p).map(_prioridad.indexOf).reduce((a, b) => a < b ? a : b);
    num hay(Map<String, dynamic> p) => p['stock'] < 0 ? 0 : p['stock'];
    final lista = todas
        .where((p) => _marca == null || marcasDe(p).contains(_marca))
        .toList()
      ..sort((a, b) {
        final o = orden(a).compareTo(orden(b));
        if (o != 0) return o;
        final s = hay(a).compareTo(hay(b));
        return s != 0 ? s : (b['ahora'] as num).compareTo(a['ahora']);
      });
    int noHay(List<Map<String, dynamic>> l) =>
        l.where((p) => p['stock'] <= 0).length;
    final tipos = <String, List<Map<String, dynamic>>>{};
    for (final p in lista) {
      (tipos[tipoDe(p)] ??= []).add(p);
    }
    final grupos = tipos.entries.toList()
      ..sort((a, b) {
        final c = noHay(b.value).compareTo(noHay(a.value));
        return c != 0 ? c : b.value.length.compareTo(a.value.length);
      });
    final antes = otroMes(_mes, -1);
    Widget chip(int? k, String texto, int n) => ChoiceChip(
          avatar: k == null
              ? null
              : CircleAvatar(backgroundColor: colorMarca[k], radius: 6),
          label: Text('$texto ($n)'),
          selected: _marca == k,
          onSelected: (_) => setState(() => _marca = k),
        );
    return [
      Text(
          'Sugerencias de pedido · ${lista.length} repuestos (${noHay(lista)} no hay)',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      Row(children: [
        IconButton.outlined(
            tooltip: 'Mes anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _mes = otroMes(_mes, -1))),
        Expanded(
            child: Text(_nombreMes(_mes),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700))),
        IconButton.outlined(
            tooltip: 'Mes siguiente',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => setState(() => _mes = otroMes(_mes, 1))),
      ]),
      Wrap(spacing: 6, runSpacing: 6, children: [
        chip(null, 'Todas', todas.length),
        for (final k in _prioridad)
          chip(k, marcasVenta[k],
              todas.where((p) => marcasDe(p).contains(k)).length),
      ]),
      const SizedBox(height: 6),
      Text(
          'Compara lo vendido en ${_nombreMes(antes)} y ${_nombreMes(_mes)} con lo que hay. Los repuestos caros (desde \$$caro) se sugieren de a 1.',
          style: const TextStyle(color: _gris, fontSize: 12)),
      if (lista.isEmpty)
        const Text('No hay nada que pedir.', style: TextStyle(color: _gris)),
      for (final g in grupos)
        Desplegable(
          titulo: g.key,
          detalle:
              '${g.value.length} para pedir${noHay(g.value) > 0 ? ' · ✕ ${noHay(g.value)} no hay' : ''}',
          hijos: [
            _tabla([
              'Repuesto',
              'Carro',
              'Vendido ${_corto(antes)}',
              'Vendido ${_corto(_mes)}',
              'Hay',
              'Pedir'
            ], [
              for (final p in g.value)
                [
                  SizedBox(
                    width: 190,
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: '${p['codigo']} ',
                          style: const TextStyle(color: _gris, fontSize: 11)),
                      TextSpan(text: p['nombre']),
                    ])),
                  ),
                  Text(marcasDe(p).map((i) => marcasVenta[i]).join(', ')),
                  Text('${p['antes']}'),
                  Text(
                      '${p['ahora']}${p['ahora'] > p['antes'] ? ' ▲' : p['ahora'] < p['antes'] ? ' ▼' : ''}'),
                  Text(p['stock'] <= 0 ? '✕ No hay' : '⚠ ${p['stock']}',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: p['stock'] <= 0 ? _rojo : _naranja)),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: '${p['pedir']}',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (p['caro'])
                      const TextSpan(
                          text: ' (caro)',
                          style: TextStyle(color: _gris, fontSize: 11)),
                  ])),
                ]
            ]),
          ],
        ),
    ];
  }

  // Igual que TiposQueFaltan del Dashboard web: tipos que hay de Mercedes y VW (están completos)
  // pero no hay o son pocos de Scania o Hino. Primero los que más se venden.
  List<Widget> _faltan() {
    const cols = ['Mercedes', 'VW', 'Scania', 'Hino'];
    final n = <String, Map<String, int>>{};
    for (final p in widget.todosProductos) {
      for (final m
          in marcasCarro(List<String>.from(p['etiquetas'] ?? const []))) {
        if (!cols.contains(m)) continue;
        final c = n[tipoDe(p)] ??= {};
        c[m] = (c[m] ?? 0) + 1;
      }
    }
    final tipoDeCodigo = {
      for (final p in widget.todosProductos) p['codigo']: tipoDe(p)
    };
    final vendidos = <String, num>{};
    for (final v in widget.todasVentas) {
      final t = tipoDeCodigo[v['codigo']];
      if (t != null) vendidos[t] = (vendidos[t] ?? 0) + v['cantidad'];
    }
    String falta(Map<String, int> c, String m) {
      final base = (c['Mercedes'] ?? 0) > (c['VW'] ?? 0)
          ? c['Mercedes'] ?? 0
          : c['VW'] ?? 0;
      return (c[m] ?? 0) == 0
          ? 'no'
          : c[m]! * 4 <= base
              ? 'pocos'
              : '';
    }

    final filas = n.entries
        .where((e) =>
            e.key != 'Sin tipo' &&
            ((e.value['Mercedes'] ?? 0) > 0 || (e.value['VW'] ?? 0) > 0) &&
            (falta(e.value, 'Scania') != '' || falta(e.value, 'Hino') != ''))
        .toList()
      ..sort((a, b) => (vendidos[b.key] ?? 0).compareTo(vendidos[a.key] ?? 0));
    return [
      Text('Tipos de repuesto que faltan de Scania e Hino (${filas.length})',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      const Text(
          'Cuántos repuestos hay de cada tipo. De Mercedes y VW están todos los tipos; si de Scania o Hino no hay o hay pocos, sale marcado. Primero los tipos que más se venden. Ojo: algún tipo puede no usarse en esos carros.',
          style: TextStyle(color: _gris, fontSize: 12)),
      const SizedBox(height: 6),
      _tabla([
        'Tipo',
        ...cols,
        'Vendidos (todas las marcas)'
      ], [
        for (final e in filas)
          [
            Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600)),
            for (final m in cols)
              if (m == 'Scania' || m == 'Hino')
                switch (falta(e.value, m)) {
                  'no' => const Text('✕ No hay',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, color: _rojo)),
                  'pocos' => Text('⚠ ${e.value[m]} (pocos)',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: _naranja)),
                  _ => Text('${e.value[m] ?? 0}'),
                }
              else
                Text('${e.value[m] ?? 0}'),
            Text('${vendidos[e.key] ?? 0}'),
          ]
      ]),
    ];
  }
}

const _rojo = Color(0xFFB91C1C);
const _naranja = Color(0xFFB45309);

// Tabla como la de la web; se mueve de lado si no entra en la pantalla.
Widget _tabla(List<String> columnas, List<List<Widget>> filas) =>
    SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 36,
        dataRowMinHeight: 36,
        dataRowMaxHeight: double.infinity,
        columnSpacing: 14,
        horizontalMargin: 4,
        headingTextStyle: const TextStyle(
            color: _gris, fontSize: 12, fontWeight: FontWeight.w600),
        dataTextStyle: const TextStyle(fontSize: 13, color: Colors.black87),
        columns: [for (final c in columnas) DataColumn(label: Text(c))],
        rows: [
          for (final f in filas)
            DataRow(cells: [for (final w in f) DataCell(w)])
        ],
      ),
    );

// Fila de un repuesto: código gris, nombre y columnas a la derecha.
Widget filaRepuesto(Map<String, dynamic> p, List<String> valores,
        {bool alerta = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(
                text: '${p['codigo']}  ',
                style: const TextStyle(color: _gris, fontSize: 12)),
            TextSpan(text: p['nombre'], style: const TextStyle(fontSize: 13)),
          ])),
        ),
        for (final v in valores)
          SizedBox(
            width: 62,
            child: Text(v,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: alerta ? FontWeight.w800 : FontWeight.w500,
                    color: alerta ? const Color(0xFFB45309) : null)),
          ),
      ]),
    );

Widget encabezadoRepuesto(List<String> columnas) => Row(children: [
      const Expanded(
          child:
              Text('Repuesto', style: TextStyle(color: _gris, fontSize: 12))),
      for (final c in columnas)
        SizedBox(
            width: 62,
            child: Text(c,
                textAlign: TextAlign.right,
                style: const TextStyle(color: _gris, fontSize: 12))),
    ]);

// Fila plegable con palabras claras ("▼ Ver repuestos" / "▲ Esconder"), para gente poco acostumbrada a la tecnología.
class Desplegable extends StatefulWidget {
  final String titulo, detalle;
  final List<Widget> hijos;
  const Desplegable(
      {super.key,
      required this.titulo,
      required this.detalle,
      required this.hijos});

  @override
  State<Desplegable> createState() => _DesplegableState();
}

class _DesplegableState extends State<Desplegable> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.titulo,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(widget.detalle,
                            style: const TextStyle(fontSize: 12, color: _gris)),
                      ]),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(_abierto ? '▲ Esconder' : '▼ Ver repuestos',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
          if (_abierto) ...widget.hijos,
        ]),
      );
}
