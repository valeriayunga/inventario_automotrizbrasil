import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart' show marcasCarro, meses;
import '../models/filtros.dart';
import '../models/prediccion.dart';
import '../models/resumen.dart';

// "Qué pedir": se abre desde el aviso del Resumen. Una pestaña por marca (Scania e Hino primero, pedido del papá),
// los tipos de repuesto con lo que hay que pedir y, en Scania e Hino, los tipos que todavía no tenemos.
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
const _todas = -1; // pestaña con todas las marcas juntas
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

  String _nombreMes(String m) =>
      '${meses[int.parse(m.substring(5)) - 1]} ${m.substring(0, 4)}';
  @override
  Widget build(BuildContext context) {
    final todas = sugerirPedido(widget.productos, widget.ventas, _mes);
    return DefaultTabController(
      length: _prioridad.length + 1,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Qué pedir'),
          centerTitle: false,
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelStyle:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: 'Todas (${todas.length})'),
              for (final k in _prioridad)
                Tab(
                  child: Row(children: [
                    CircleAvatar(backgroundColor: colorMarca[k], radius: 6),
                    const SizedBox(width: 6),
                    Text(
                        '${k == otras ? 'Otras' : marcasVenta[k]} (${todas.where((p) => marcasDe(p).contains(k)).length})'),
                  ]),
                ),
            ],
          ),
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(children: [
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
          ),
          Expanded(
            child: TabBarView(children: [
              _deMarca(_todas, [...todas]),
              for (final k in _prioridad)
                _deMarca(
                    k, todas.where((p) => marcasDe(p).contains(k)).toList()),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _deMarca(int marca, List<Map<String, dynamic>> filas) {
    final antes = otroMes(_mes, -1);
    // Scania e Hino primero (se nota en la pestaña Todas), luego lo que no hay, luego lo más vendido
    int orden(Map<String, dynamic> p) =>
        marcasDe(p).map(_prioridad.indexOf).reduce((a, b) => a < b ? a : b);
    filas.sort((a, b) {
      final o = orden(a).compareTo(orden(b));
      if (o != 0) return o;
      final s = (a['stock'] < 0 ? 0 : a['stock'] as num)
          .compareTo(b['stock'] < 0 ? 0 : b['stock'] as num);
      return s != 0 ? s : (b['ahora'] as num).compareTo(a['ahora']);
    });
    final tipos = <String, List<Map<String, dynamic>>>{};
    for (final p in filas) {
      (tipos[tipoDe(p)] ??= []).add(p);
    }
    int noHay(List<Map<String, dynamic>> l) =>
        l.where((p) => p['stock'] <= 0).length;
    final grupos = tipos.entries.toList()
      ..sort((a, b) {
        final c = noHay(b.value).compareTo(noHay(a.value));
        return c != 0 ? c : b.value.length.compareTo(a.value.length);
      });
    return ListView(padding: const EdgeInsets.all(12), children: [
      Text('${filas.length} para pedir · ${noHay(filas)} no hay',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      Text(
          'Compara lo vendido en ${_nombreMes(antes)} y ${_nombreMes(_mes)} con lo que hay. Los caros (desde \$$caro) se sugieren de a 1.',
          style: const TextStyle(color: _gris, fontSize: 12)),
      const SizedBox(height: 6),
      if (filas.isEmpty)
        const Text('No hay nada que pedir.', style: TextStyle(color: _gris)),
      for (final g in grupos)
        Desplegable(
          titulo: g.key,
          detalle:
              '${g.value.length} para pedir${noHay(g.value) > 0 ? ' · ✕ ${noHay(g.value)} no hay' : ''}',
          hijos: [
            encabezadoRepuesto(['Hay', 'Pedir']),
            for (final p in g.value)
              filaRepuesto(
                  p,
                  [
                    p['stock'] <= 0 ? '✕ No hay' : '⚠ ${p['stock']}',
                    '${p['pedir']}${p['caro'] ? ' (caro)' : ''}',
                  ],
                  alerta: p['stock'] <= 0),
          ],
        ),
      if (marca == 1 || marca == 3) ..._faltan(marcasVenta[marca]),
    ]);
  }

  // Tipos que hay de Mercedes o VW (están completos) pero no o pocos de esta marca. Primero los que más se venden.
  List<Widget> _faltan(String marca) {
    final n = <String, Map<String, int>>{};
    for (final p in widget.todosProductos) {
      for (final m
          in marcasCarro(List<String>.from(p['etiquetas'] ?? const []))) {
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
    final filas = [
      for (final e in n.entries)
        if (e.key != 'Sin tipo')
          if (((e.value['Mercedes'] ?? 0) > (e.value['VW'] ?? 0)
                      ? e.value['Mercedes']
                      : e.value['VW']) ??
                  0
              case final base
              when base > 0 && (e.value[marca] ?? 0) * 4 <= base)
            (e.key, e.value[marca] ?? 0, base)
    ]..sort((a, b) => (vendidos[b.$1] ?? 0).compareTo(vendidos[a.$1] ?? 0));
    return [
      const SizedBox(height: 20),
      Text('Tipos que faltan de $marca (${filas.length})',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      Text(
          'De Mercedes y VW están todos los tipos. Estos de $marca no hay o hay pocos. Ojo: algún tipo puede no usarse en $marca.',
          style: const TextStyle(color: _gris, fontSize: 12)),
      const SizedBox(height: 6),
      for (final (tipo, hay, base) in filas)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE2E8F0)))),
          child: Row(children: [
            Expanded(
                child: Text(tipo,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600))),
            Text(hay == 0 ? '✕ No hay' : '⚠ $hay (pocos)',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: hay == 0
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFFB45309))),
            SizedBox(
                width: 110,
                child: Text('Mercedes/VW: $base',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: _gris, fontSize: 12))),
          ]),
        ),
    ];
  }
}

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
