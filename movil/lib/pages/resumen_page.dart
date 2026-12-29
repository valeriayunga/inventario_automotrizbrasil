import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart';
import '../models/filtros.dart';
import '../models/prediccion.dart';
import '../models/resumen.dart';
import '../services/inventario_service.dart';
import 'por_cobrar_page.dart' show dinero;
import 'que_pedir_page.dart';

// Resumen del negocio, igual que el Dashboard de la web: los filtros de arriba (carro, sistema, tipo)
// cambian todo lo de abajo. Las ventas salen de supabase/ventas.sql (cuando se carga el Excel y baja el stock).
const _morado = Color(0xFF4F46E5);
const _rojo = Color(0xFFDC2626);
const _ambar = Color(0xFFD97706);
const _gris = Color(0xFF64748B);
const _grupos = {'carro': 'Carro', 'sistema': 'Sistema', 'tipo': 'Tipo'};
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
  String _modo = 'semana'; // como la web: semana, mes o anio
  DateTime?
      _dia; // cualquier día del periodo elegido; null = el de la última venta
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
      _ventas(vendidas, lista),
      const SizedBox(height: 12),
      _avisoPedir(lista, vendidas, productos, ventas),
      const SizedBox(height: 12),
      _porMarca(lista, filtros),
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
              encabezadoRepuesto(['Stock', 'Mínimo']),
              for (final p in orden.take(_maxFilas))
                filaRepuesto(
                    p, ['${p['stock']}', '${p['stock_minimo'] ?? '—'}'],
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

  Widget _ventas(
      List<Map<String, dynamic>> ventas, List<Map<String, dynamic>> lista) {
    final ultima = ventas.isEmpty
        ? null
        : ventas
            .map((v) => v['fecha'] as String)
            .reduce((a, b) => a.compareTo(b) > 0 ? a : b);
    final elegido = _dia ??
        (ultima == null ? DateTime.now() : DateTime.parse(ultima).toLocal());
    final barras = barrasVentas(_modo, elegido, ventas,
        marcasDe: {for (final p in lista) p['codigo']: marcasDe(p)});
    final maximo = barras.map((b) => b.total).fold<double>(1, max);
    final tocada =
        _barra != null && _barra! < barras.length ? barras[_barra!] : null;
    final titulo = switch (_modo) {
      'semana' => 'Semana del ${barras.first.largo} al ${barras.last.largo}',
      'mes' => '${meses[elegido.month - 1]} ${elegido.year}',
      _ => '${elegido.year}',
    };
    final total = barras.fold<double>(0, (s, b) => s + b.total);
    void mover(int paso) => setState(() {
          _barra = null;
          _dia = switch (_modo) {
            'semana' =>
              DateTime(elegido.year, elegido.month, elegido.day + 7 * paso),
            'mes' => DateTime(elegido.year, elegido.month + paso, 1),
            _ => DateTime(elegido.year + paso, 1, 1),
          };
        });
    return _seccion('Ventas · ${dinero(total)}', [
      SegmentedButton(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'semana', label: Text('Por semana')),
          ButtonSegment(value: 'mes', label: Text('Por mes')),
          ButtonSegment(value: 'anio', label: Text('Por año')),
        ],
        selected: {_modo},
        onSelectionChanged: (s) => setState(() {
          _modo = s.first;
          _barra = null;
        }),
      ),
      const SizedBox(height: 8),
      Row(children: [
        IconButton.outlined(
            tooltip: 'Anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => mover(-1)),
        Expanded(
            child: Text(titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700))),
        IconButton.outlined(
            tooltip: 'Siguiente',
            icon: const Icon(Icons.chevron_right),
            onPressed: () => mover(1)),
      ]),
      const SizedBox(height: 12),
      if (ventas.isEmpty)
        const Text('Todavía no hay ventas.', style: TextStyle(color: _gris))
      else ...[
        SizedBox(
          height: 190,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, b) in barras.indexed)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _barra = _barra == i ? null : i),
                  child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (b.total > 0 && barras.length <= 12)
                          FittedBox(
                              child: Text('\$${b.total.round()}',
                                  style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600))),
                        if (b.total == 0)
                          Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              height: 2,
                              color: const Color(0xFFE2E8F0))
                        else
                          // pedazos de colores por marca: Mercedes abajo; 2px de aire entre pedazos
                          Opacity(
                            opacity: _barra == null || _barra == i ? 1 : .45,
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4)),
                              child: Container(
                                margin: EdgeInsets.symmetric(
                                    horizontal: barras.length > 12 ? 1 : 3),
                                height: max(4, 130 * b.total / maximo),
                                child: Column(children: [
                                  for (var k = marcasVenta.length - 1;
                                      k >= 0;
                                      k--)
                                    if (b.marca[k] > 0)
                                      Expanded(
                                        flex: max(
                                            1,
                                            (b.marca[k] * 1000 / b.total)
                                                .round()),
                                        child: Container(
                                            margin: const EdgeInsets.only(
                                                bottom: 2),
                                            color: colorMarca[k]),
                                      ),
                                ]),
                              ),
                            ),
                          ),
                        const SizedBox(height: 4),
                        // en el mes (31 barras) solo algunos números, para que no se amontonen
                        Text(
                            barras.length > 12 && (i + 1) % 5 != 0 && i != 0
                                ? ''
                                : b.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.visible,
                            softWrap: false,
                            style: const TextStyle(fontSize: 10, color: _gris)),
                      ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 8),
        Text(
          tocada == null
              ? 'Toca una barra para ver cuánto se vendió.'
              : '${tocada.largo}: ${dinero(tocada.total)} · ${tocada.unidades} unidades',
          style: TextStyle(
              color: tocada == null ? _gris : Colors.black87,
              fontWeight: tocada == null ? FontWeight.w400 : FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
            tocada == null
                ? 'Toca una marca para ver qué se vendió en todo el periodo:'
                : 'Toca una marca para ver qué se vendió ese día:',
            style: const TextStyle(color: _gris, fontSize: 12)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var k = 0; k < marcasVenta.length; k++)
            ActionChip(
              avatar: CircleAvatar(backgroundColor: colorMarca[k], radius: 7),
              label: Text(
                  '${marcasVenta[k]} ${dinero(tocada?.marca[k] ?? barras.fold<double>(0, (s, b) => s + b.marca[k]))}'),
              onPressed: () => _verMarca(
                  k,
                  tocada?.largo ?? titulo,
                  [
                    for (final b in tocada == null ? barras : [tocada])
                      ...b.ventas
                  ],
                  lista),
            ),
        ]),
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
    return _plegable('Repuestos por marca de carro', [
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

  // Ventanita al tocar una marca: qué tipos de repuesto se vendieron, y cuáles exactamente.
  void _verMarca(int marca, String titulo, List<Map<String, dynamic>> ventas,
      List<Map<String, dynamic>> lista) {
    final prod = {for (final p in lista) p['codigo']: p};
    final tipos = <String, (double, int, Map<String, (String, int, double)>)>{};
    for (final v in ventas) {
      final p = prod[v['codigo']];
      final ms = p == null ? const [otras] : marcasDe(p);
      if (!ms.contains(marca)) continue;
      final tipo = p == null ? 'Sin tipo' : tipoDe(p);
      final valor = v['cantidad'] * v['precio'] / ms.length;
      final (t, u, reps) =
          tipos[tipo] ?? (0.0, 0, <String, (String, int, double)>{});
      final (n, ru, rt) =
          reps[v['codigo']] ?? (p?['nombre'] as String? ?? '', 0, 0.0);
      reps[v['codigo']] = (n, ru + (v['cantidad'] as int), rt + valor);
      tipos[tipo] = (t + valor, u + (v['cantidad'] as int), reps);
    }
    final orden = tipos.entries.toList()
      ..sort((a, b) => b.value.$1.compareTo(a.value.$1));
    final total = orden.fold<double>(0, (s, e) => s + e.value.$1);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        maxChildSize: .95,
        builder: (_, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Row(children: [
                CircleAvatar(backgroundColor: colorMarca[marca], radius: 8),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(
                        '${marcasVenta[marca]} · $titulo: ${dinero(total)}',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700))),
              ]),
              const SizedBox(height: 8),
              FilledButton.tonal(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('✕ Cerrar ventana')),
              const SizedBox(height: 8),
              if (orden.isEmpty)
                const Text('No se vendió nada de esta marca.',
                    style: TextStyle(color: _gris)),
              for (final e in orden)
                Desplegable(
                  titulo: e.key,
                  detalle: '${dinero(e.value.$1)} · ${e.value.$2} u.',
                  hijos: [
                    for (final r
                        in (e.value.$3.entries.toList()
                          ..sort((a, b) => b.value.$3.compareTo(a.value.$3))))
                      filaRepuesto({'codigo': r.key, 'nombre': r.value.$1},
                          ['${r.value.$2} u.', dinero(r.value.$3)]),
                  ],
                ),
            ]),
      ),
    );
  }

  // Aviso grande: cuántos hay para pedir; al tocarlo se abre la pantalla "Qué pedir".
  Widget _avisoPedir(
      List<Map<String, dynamic>> lista,
      List<Map<String, dynamic>> vendidas,
      List<Map<String, dynamic>> productos,
      List<Map<String, dynamic>> ventas) {
    if (vendidas.isEmpty) return const SizedBox.shrink();
    final mes = vendidas
        .map((v) => v['fecha'] as String)
        .reduce((a, b) => a.compareTo(b) > 0 ? a : b)
        .substring(0, 7);
    final sugeridos = sugerirPedido(lista, vendidas, mes);
    final noHay = sugeridos.where((p) => p['stock'] <= 0).length;
    return Material(
      color: const Color(0xFFFFF7ED),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFFDBA74), width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => QuePedirPage(
                    productos: lista,
                    ventas: vendidas,
                    todosProductos: productos,
                    todasVentas: ventas,
                    mes: mes))),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            const Text('🛒', style: TextStyle(fontSize: 30)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${sugeridos.length} repuestos para pedir',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('$noHay no hay · Ver sugerencias',
                        style: const TextStyle(color: Color(0xFF9A3412))),
                  ]),
            ),
            const Icon(Icons.chevron_right, size: 30),
          ]),
        ),
      ),
    );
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
        encabezadoRepuesto(['Unid.', 'Total']),
        for (final e in filas.take(20))
          filaRepuesto({'codigo': e.key, 'nombre': nombre[e.key] ?? ''},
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
      encabezadoRepuesto(['Stock', 'Valor']),
      for (final p in filas.take(10))
        filaRepuesto(p, ['${p['stock']}', dinero(valorDe(p))]),
    ]);
  }
}
