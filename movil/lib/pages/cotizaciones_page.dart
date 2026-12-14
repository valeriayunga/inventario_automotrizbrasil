import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart';
import '../services/inventario_service.dart';
import 'por_cobrar_page.dart' show dinero, fechaCorta, nombreCliente;

// Cotizaciones guardadas desde el carrito, agrupadas por cliente (igual que la web).
// Se puede cambiar la cantidad, el descuento y quitar repuestos; el precio nunca se escribe a mano.
class CotizacionesPage extends StatefulWidget {
  const CotizacionesPage({super.key});

  @override
  State<CotizacionesPage> createState() => _CotizacionesPageState();
}

class _Datos {
  final List<Map<String, dynamic>> cotizaciones;
  final Map<String, List<double>> precios; // {codigo: [precio1, precio3]}
  final Map<String, String> apodos;
  _Datos(this.cotizaciones, this.precios, this.apodos);
}

class _CotizacionesPageState extends State<CotizacionesPage> {
  final _service = InventarioService();
  late Future<_Datos> _datos = _cargar();

  Future<_Datos> _cargar() async {
    final c = await _service.cotizaciones();
    final codigos = {
      for (final x in c)
        for (final i in x['items'] as List) i['codigo'] as String
    };
    final [precios, apodos] = await Future.wait([
      _service.precios([...codigos]),
      _service.apodos([
        ...{for (final x in c) x['cliente'] as String}
      ]),
    ]);
    return _Datos(
        c, precios as Map<String, List<double>>, apodos as Map<String, String>);
  }

  Future<void> _actualizar() async {
    setState(() => _datos = _cargar());
    await _datos;
  }

  Future<void> _cambiar(Map<String, dynamic> c, List<Item> items) async {
    final total = totalItems(items);
    setState(() {
      c['items'] = items;
      c['total'] = total;
    });
    try {
      await _service.cambiarCotizacion(c['id'], items, total);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      _actualizar();
    }
  }

  Future<void> _borrar(Map<String, dynamic> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar esta cotización?'),
        content: Text(
            '${c['cliente']} · ${fechaCorta(DateTime.parse(c['fecha']).toLocal())} · ${dinero(c['total'])}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    await _service.borrarCotizacion(c['id']);
    _actualizar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cotizaciones')),
      body: RefreshIndicator(
        onRefresh: _actualizar,
        child: FutureBuilder(
          future: _datos,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('Error: ${snap.error}',
                    style: const TextStyle(color: Colors.red))
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final d = snap.data!;
            final porCliente = <String, List<Map<String, dynamic>>>{};
            for (final c in d.cotizaciones) {
              (porCliente[c['cliente'] as String] ??= []).add(c);
            }
            if (porCliente.isEmpty) {
              return ListView(children: const [
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Todavía no hay cotizaciones. Arma el carrito y toca "Cotizar".',
                      textAlign: TextAlign.center),
                ),
              ]);
            }
            return ListView(padding: const EdgeInsets.all(12), children: [
              for (final MapEntry(key: cliente, value: cots)
                  in porCliente.entries)
                Card(
                  child: ExpansionTile(
                    title: nombreCliente(cliente, d.apodos[cliente]),
                    subtitle: Text(
                        '${cots.length} ${cots.length == 1 ? 'cotización' : 'cotizaciones'} · última ${fechaCorta(DateTime.parse(cots.first['fecha']).toLocal())}'),
                    children: [for (final c in cots) _cotizacion(c, d.precios)],
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _cotizacion(
      Map<String, dynamic> c, Map<String, List<double>> precios) {
    final items = [for (final i in c['items'] as List) Item.from(i)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        Row(children: [
          Text(
              'N° ${c['id']} · ${fechaCorta(DateTime.parse(c['fecha']).toLocal())}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          Text(dinero(c['total']),
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Borrar cotización',
            onPressed: () => _borrar(c),
          ),
        ]),
        for (final (n, i) in items.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(i['nombre'],
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                if (items.length > 1)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Quitar de la cotización',
                    onPressed: () => _cambiar(c, [...items]..removeAt(n)),
                  ),
              ]),
              Row(children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove_circle_outline),
                  tooltip: 'Quitar uno',
                  onPressed: i['cant'] > 1
                      ? () => _cambiar(c, cambiarCant(items, n, -1))
                      : null,
                ),
                Text('${i['cant']}', style: const TextStyle(fontSize: 16)),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: 'Sumar uno',
                  onPressed: () => _cambiar(c, cambiarCant(items, n, 1)),
                ),
                Text('× ${dinero(i['precio'])}'),
                const Spacer(),
                Text(dinero(i['cant'] * i['precio']),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ]),
              if ((precios[i['codigo']]?[1] ?? 0) > 0)
                Row(children: [
                  const Text('Descuento'),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Sí'),
                    selected: i['descuento'] == true,
                    selectedColor: Colors.green.shade200,
                    onSelected: (_) => _cambiar(c, [
                      for (final (k, x) in items.indexed)
                        k == n
                            ? conDescuento(x, precios[x['codigo']]![0],
                                precios[x['codigo']]![1], true)
                            : x
                    ]),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('No'),
                    selected: i['descuento'] != true,
                    selectedColor: Colors.red.shade200,
                    onSelected: (_) => _cambiar(c, [
                      for (final (k, x) in items.indexed)
                        k == n
                            ? conDescuento(x, precios[x['codigo']]![0],
                                precios[x['codigo']]![1], false)
                            : x
                    ]),
                  ),
                ]),
            ]),
          ),
      ]),
    );
  }
}
