import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart';
import '../models/filtros.dart';
import '../models/prediccion.dart';
import '../models/resumen.dart';
import '../services/inventario_service.dart';
import 'por_cobrar_page.dart' show dinero;

// Resumen del negocio, igual que el Dashboard de la web: los filtros de arriba (carro, sistema, tipo)
// cambian todo lo de abajo. Las ventas salen de supabase/ventas.sql (cuando se carga el Excel y baja el stock).
const _morado = Color(0xFF4F46E5);
const _rojo = Color(0xFFDC2626);
const _ambar = Color(0xFFD97706);
const _gris = Color(0xFF64748B);
const _grupos = {'carro': 'Carro', 'sistema': 'Sistema', 'tipo': 'Tipo'};
const _diasPedir =
    60; // días de ventas para que lo de "qué pedir" por ventas tenga sentido
const _diasQuietos = 180;
const _maxFilas = 300;

class ResumenPage extends StatefulWidget {
  const ResumenPage({super.key});

  @override
  State<ResumenPage> createState() => _ResumenPageState();
}

typedef _Datos = (
  List<Map<String, dynamic>> productos,
  List<Map<String, dynamic>> ventas,
  Map<String, List<String>> filtros
);

class _ResumenPageState extends State<ResumenPage> {
  final _service = InventarioService();
  late Future<_Datos> _datos = _cargar();
  final _elegidos = <String, String>{};
  String? _ver; // cuadrito abierto: 'agotados', 'bajo' o 'todos'
  bool _verValor = false;
  String _periodo = 'mes';
  int? _barra; // barra tocada en la gráfica

  Future<_Datos> _cargar() async {
    final [p, v] =
        await Future.wait([_service.productosResumen(), _service.ventas()]);
    return (p, v, await _service.cargarFiltros());
  }

  Future<void> _actualizar() async {
    setState(() => _datos = _cargar());
    await _datos;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: const Text('Resumen del negocio'), centerTitle: false),
        body: RefreshIndicator(
          onRefresh: _actualizar,
          child: FutureBuilder(
            future: _datos,
            builder: (context, s) {
              if (s.hasError) {
                return ListView(padding: const EdgeInsets.all(16), children: [
                  Text('Error al consultar: ${s.error}',
                      style: const TextStyle(color: Colors.red))
                ]);
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return _contenido(s.data!);
            },
          ),
        ),
      );

  Widget _contenido(_Datos d) {
    final (productos, ventas, filtros) = d;
    final lista = productos.where((p) {
      final et = List<String>.from(p['etiquetas'] ?? const []);
      return _elegidos.entries.every((e) => et.contains('${e.key}:${e.value}'));
    }).toList();
    final codigos = {for (final p in lista) p['codigo']};
    final vendidas =
        ventas.where((v) => codigos.contains(v['codigo'])).toList();
    final primera = ventas.isEmpty
        ? DateTime.now()
        : ventas
            .map((v) => DateTime.parse(v['fecha']))
            .reduce((a, b) => a.isBefore(b) ? a : b);
    final dias = DateTime.now().difference(primera).inDays;
    final cuadros = {
      'agotados': (
        'Agotados',
        Icons.cancel_outlined,
        _rojo,
        lista.where((p) => p['stock'] <= 0).toList()
      ),
      'bajo': (
        'Bajo el mínimo',
        Icons.warning_amber_rounded,
        _ambar,
        lista.where(bajoMinimo).toList()
      ),
      'todos': ('Productos', Icons.inventory_2_outlined, _gris, lista),
    };
    final valor = lista.fold<double>(
        0,
        (s, p) =>
            s + max<num>(p['stock'], 0) * (p['costo_promedio'] as num? ?? 0));

    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final g in _grupos.entries) _filtro(g.key, g.value, filtros),
        if (_elegidos.isNotEmpty)
          ActionChip(
            avatar: const Icon(Icons.close, size: 18),
            label: const Text('Quitar filtros'),
            onPressed: () => setState(_elegidos.clear),
          ),
      ]),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.3,
        children: [
          for (final c in cuadros.entries.take(2))
            _cuadro(
                c.key, c.value.$1, c.value.$2, c.value.$3, c.value.$4.length),
          _caja(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Valor (al costo)',
                      style: TextStyle(color: _gris, fontSize: 12)),
                  const Spacer(),
                  FittedBox(
                    child: Text(_verValor ? dinero(valor) : '\$ • • • • •',
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact),
                    icon: Icon(_verValor
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined),
                    label: Text(_verValor ? 'Ocultar' : 'Ver'),
                    onPressed: () => setState(() => _verValor = !_verValor),
                  ),
                ],
              ),
              onTap: null),
          _cuadro('todos', 'Productos', Icons.inventory_2_outlined, _gris,
              lista.length),
        ],
      ),
      if (_ver != null) _listaCuadro(cuadros[_ver]!.$1, cuadros[_ver]!.$4),
      const SizedBox(height: 12),
      _ventas(vendidas),
      const SizedBox(height: 12),
      _porMarca(lista, filtros),
      const SizedBox(height: 12),
      _quePedir(lista, vendidas, dias),
      const SizedBox(height: 12),
      _sinMovimiento(lista, vendidas, dias),
      const SizedBox(height: 12),
      _masVendidos(lista, vendidas),
      const SizedBox(height: 12),
      _masDinero(lista),
    ]);
  }

  Widget _filtro(String g, String titulo, Map<String, List<String>> filtros) {
    final valor = _elegidos[g];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: valor == null ? Colors.white : const Color(0xFFEEF2FF),
        border: Border.all(
            color: valor == null ? const Color(0xFFCBD5E1) : _morado),
        borderRadius: BorderRadius.circular(20),
      ),
      child: DropdownButton<String?>(
        value: valor,
        underline: const SizedBox.shrink(),
        style: TextStyle(
            color: valor == null ? Colors.black87 : _morado,
            fontWeight: valor == null ? FontWeight.w400 : FontWeight.w700),
        hint: Text('$titulo: todos'),
        items: [
          DropdownMenuItem(value: null, child: Text('$titulo: todos')),
          for (final f in filtros[g] ?? const <String>[])
            DropdownMenuItem(value: f, child: Text(f)),
        ],
        onChanged: (v) =>
            setState(() => v == null ? _elegidos.remove(g) : _elegidos[g] = v),
      ),
    );
  }

  Widget _caja(Widget hijo,
          {VoidCallback? onTap, Color? borde, bool abierto = false}) =>
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
              color: abierto ? _morado : const Color(0xFFE2E8F0),
              width: abierto ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: borde == null
                ? null
                : BoxDecoration(
                    border: Border(left: BorderSide(color: borde, width: 4))),
            padding: const EdgeInsets.all(14),
            child: hijo,
          ),
        ),
      );

  // Cuadrito de arriba: al tocarlo se ven los repuestos que cuenta.
  Widget _cuadro(String k, String titulo, IconData icono, Color color, int n) {
    final abierto = _ver == k;
    return _caja(
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(
              child: Text(titulo,
                  style: const TextStyle(color: _gris, fontSize: 13))),
        ]),
        const Spacer(),
        Text('$n',
            style: TextStyle(
                fontSize: k == 'todos' ? 22 : 32,
                fontWeight: FontWeight.w800,
                color: k == 'todos' ? _gris : Colors.black87)),
        const Spacer(),
        Text(abierto ? '▲ Ocultar' : '▼ Ver cuáles',
            style: const TextStyle(
                color: _morado, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
      onTap: () => setState(() => _ver = abierto ? null : k),
      borde: k == 'todos' ? null : color,
      abierto: abierto,
    );
  }

  Widget _seccion(String titulo, List<Widget> hijos, {Widget? extra}) =>
      _caja(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(titulo,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700))),
          if (extra != null) extra,
        ]),
        const SizedBox(height: 10),
        ...hijos,
      ]));

  Widget _fila(Map<String, dynamic> p, List<String> valores,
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

  Widget _encabezado(List<String> columnas) => Row(children: [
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

  Widget _listaCuadro(String titulo, List<Map<String, dynamic>> filas) {
    final orden = [...filas]
      ..sort((a, b) => (a['stock'] as num).compareTo(b['stock']));
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: _seccion(
          '$titulo (${filas.length})',
          [
            if (filas.isEmpty)
              const Text('No hay ninguno.', style: TextStyle(color: _gris))
            else ...[
              _encabezado(['Stock', 'Mínimo']),
              for (final p in orden.take(_maxFilas))
                _fila(p, ['${p['stock']}', '${p['stock_minimo'] ?? '—'}'],
                    alerta: p['stock'] <= 0 || bajoMinimo(p)),
              if (filas.length > _maxFilas)
                const Text(
                    'Se ven los primeros 300. Usa los filtros de arriba para ver menos.',
                    style: TextStyle(color: _gris)),
            ],
          ],
          extra: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _ver = null))),
    );
  }

  Widget _ventas(List<Map<String, dynamic>> ventas) {
    final barras = barrasVentas(_periodo, ventas);
    final maximo = barras.map((b) => b.total).fold<double>(1, max);
    final tocada =
        _barra != null && _barra! < barras.length ? barras[_barra!] : null;
    final nombre = {'mes': 'por mes', 'semana': 'por semana', 'dia': 'por día'};
    return _seccion('Ventas ${nombre[_periodo]}', [
      SegmentedButton(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'mes', label: Text('Por mes')),
          ButtonSegment(value: 'semana', label: Text('Por semana')),
          ButtonSegment(value: 'dia', label: Text('Por día')),
        ],
        selected: {_periodo},
        onSelectionChanged: (s) => setState(() {
          _periodo = s.first;
          _barra = null;
        }),
      ),
      const SizedBox(height: 12),
      if (ventas.isEmpty)
        const Text(
            'Todavía no hay ventas. Se cuentan solas cada vez que se carga el Excel y baja el stock.',
            style: TextStyle(color: _gris))
      else ...[
        SizedBox(
          height: 170,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, b) in barras.indexed)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _barra = i),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          height:
                              b.total == 0 ? 2 : max(4, 130 * b.total / maximo),
                          decoration: BoxDecoration(
                            color: b.total == 0
                                ? const Color(0xFFE2E8F0)
                                : _barra == i
                                    ? const Color(0xFF312E81)
                                    : _morado,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        RotatedBox(
                          quarterTurns: 3,
                          child: Text(b.nombre,
                              style:
                                  const TextStyle(fontSize: 10, color: _gris)),
                        ),
                      ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text(
          tocada == null
              ? 'Toca una barra para ver cuánto se vendió.'
              : '${_periodo == 'semana' ? 'Semana del ' : ''}${tocada.nombre}: ${dinero(tocada.total)} · ${tocada.unidades} unidades',
          style: TextStyle(
              color: tocada == null ? _gris : Colors.black87,
              fontWeight: tocada == null ? FontWeight.w400 : FontWeight.w700),
        ),
      ],
    ]);
  }

  // Cuántos repuestos hay por marca de carro, con su logo. Tocar una marca = filtro Carro de arriba.
  Widget _porMarca(
      List<Map<String, dynamic>> lista, Map<String, List<String>> filtros) {
    final filas = contar([
      for (final p in lista)
        ...marcasCarro(List<String>.from(p['etiquetas'] ?? const []))
    ]).where((e) => e.key != 'Sin marca').toList();
    final maximo = filas.isEmpty ? 1 : filas.first.value;
    String? filtroDe(String m) => (filtros['carro'] ?? const <String>[])
        .where((f) => f == m || f == '$m (todos)')
        .firstOrNull;
    return _seccion('Repuestos por marca de carro', [
      if (filas.isEmpty)
        const Text('No hay repuestos con esos filtros.',
            style: TextStyle(color: _gris)),
      for (final e in filas)
        InkWell(
          onTap: filtroDe(e.key) == null
              ? null
              : () => setState(() {
                    final f = filtroDe(e.key)!;
                    _elegidos['carro'] == f
                        ? _elegidos.remove('carro')
                        : _elegidos['carro'] = f;
                  }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                width: 30,
                height: 30,
                child: Image.network(logoDe(e.key),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              const SizedBox(width: 8),
              SizedBox(
                  width: 82,
                  child: Text(e.key,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: _elegidos['carro'] == filtroDe(e.key)
                              ? FontWeight.w800
                              : FontWeight.w500))),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                      value: e.value / maximo,
                      minHeight: 10,
                      color: _morado,
                      backgroundColor: const Color(0xFFEEF2FF)),
                ),
              ),
              SizedBox(
                  width: 46,
                  child: Text('${e.value}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
        ),
    ]);
  }

  Widget _esperando(int dias, int hacen, String que) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 8),
        Text(
            '$que desde el ${fechaCorta(DateTime.now().add(Duration(days: max(hacen - dias, 0))))}.',
            style: const TextStyle(color: _gris)),
        const SizedBox(height: 6),
        LinearProgressIndicator(
            value: min(dias / hacen, 1),
            color: _morado,
            backgroundColor: const Color(0xFFEEF2FF)),
      ]);

  Widget _quePedir(List<Map<String, dynamic>> lista,
      List<Map<String, dynamic>> ventas, int dias) {
    final conVentas = dias >= _diasPedir;
    final todas = quePedir(lista, ventas, conVentas: conVentas);
    return _seccion(
        'Qué hay que pedir${todas.isEmpty ? '' : ' (${todas.length})'}', [
      if (todas.isEmpty)
        Text(
            conVentas
                ? 'Todo alcanza para más de un mes.'
                : 'Nada está bajo su mínimo.',
            style: const TextStyle(color: _gris))
      else ...[
        _encabezado(['Stock', 'Mínimo', if (conVentas) 'Alcanza']),
        for (final p in todas.take(15))
          _fila(
              p,
              [
                '${p['stock']}',
                '${p['stock_minimo'] ?? '—'}',
                if (conVentas)
                  p['alcanza'] == null
                      ? '—'
                      : p['alcanza'] < 1
                          ? 'Ya no hay'
                          : '${(p['alcanza'] as num).round()} días',
              ],
              alerta: bajoMinimo(p)),
      ],
      if (!conVentas)
        _esperando(dias, _diasPedir,
            'Además, avisará de los repuestos que se venden rápido'),
    ]);
  }

  // Repuestos con stock que no se venden hace 6 meses: plata parada.
  Widget _sinMovimiento(List<Map<String, dynamic>> lista,
      List<Map<String, dynamic>> ventas, int dias) {
    if (dias < _diasQuietos) {
      return _seccion('Sin moverse en 6 meses', [
        _esperando(dias, _diasQuietos,
            'Mostrará los repuestos que no se venden hace 6 meses')
      ]);
    }
    final hace = DateTime.now().subtract(const Duration(days: _diasQuietos));
    final vendidos = {
      for (final v in ventas)
        if (DateTime.parse(v['fecha']).isAfter(hace)) v['codigo']
    };
    double valorDe(Map<String, dynamic> p) =>
        p['stock'] * (p['costo_promedio'] as num? ?? 0);
    final quietos = lista
        .where((p) => p['stock'] > 0 && !vendidos.contains(p['codigo']))
        .toList()
      ..sort((a, b) => valorDe(b).compareTo(valorDe(a)));
    return _seccion('Sin moverse en 6 meses', [
      Text(
          '${quietos.length} repuestos · ${dinero(quietos.fold<double>(0, (s, p) => s + valorDe(p)))} parados (al costo)',
          style: const TextStyle(color: _gris)),
      const SizedBox(height: 6),
      _encabezado(['Stock', 'Valor']),
      for (final p in quietos.take(15))
        _fila(p, ['${p['stock']}', dinero(valorDe(p))]),
    ]);
  }

  Widget _plegable(String titulo, List<Widget> hijos) => _caja(
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: Text(titulo,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            children: hijos,
          ),
        ),
      );

  Widget _masVendidos(
      List<Map<String, dynamic>> lista, List<Map<String, dynamic>> ventas) {
    final nombre = {for (final p in lista) p['codigo']: p['nombre']};
    final n = <String, (int, double)>{};
    for (final v in ventas) {
      final (u, t) = n[v['codigo']] ?? (0, 0.0);
      n[v['codigo']] =
          (u + (v['cantidad'] as int), t + v['cantidad'] * v['precio']);
    }
    final filas = n.entries.toList()
      ..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    return _plegable('Top 20: más vendidos', [
      if (filas.isEmpty)
        const Text('Todavía no hay ventas con estos filtros.',
            style: TextStyle(color: _gris))
      else ...[
        _encabezado(['Unid.', 'Total']),
        for (final e in filas.take(20))
          _fila({'codigo': e.key, 'nombre': nombre[e.key] ?? ''},
              ['${e.value.$1}', dinero(e.value.$2)]),
      ],
    ]);
  }

  Widget _masDinero(List<Map<String, dynamic>> lista) {
    double valorDe(Map<String, dynamic> p) =>
        p['stock'] * (p['costo_promedio'] as num? ?? 0);
    final filas = lista.where((p) => p['stock'] > 0).toList()
      ..sort((a, b) => valorDe(b).compareTo(valorDe(a)));
    return _plegable('Top 10: más dinero en inventario', [
      _encabezado(['Stock', 'Valor']),
      for (final p in filas.take(10))
        _fila(p, ['${p['stock']}', dinero(valorDe(p))]),
    ]);
  }
}
