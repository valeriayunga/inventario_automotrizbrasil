import 'package:material_ui/material_ui.dart';
import '../services/inventario_service.dart';

String _dinero(num n) => '\$${n.toStringAsFixed(2)}';
String _fecha(String iso) {
  final f = DateTime.parse(iso).toLocal();
  return '${f.day}/${f.month}/${f.year}';
}

// Cotizaciones guardadas desde el carrito, agrupadas por cliente (igual que la web).
class CotizacionesPage extends StatefulWidget {
  const CotizacionesPage({super.key});

  @override
  State<CotizacionesPage> createState() => _CotizacionesPageState();
}

class _CotizacionesPageState extends State<CotizacionesPage> {
  final _service = InventarioService();
  late Future<List<Map<String, dynamic>>> _lista = _service.cotizaciones();

  Future<void> _borrar(Map<String, dynamic> c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Borrar esta cotización?'),
        content: Text(
            '${c['cliente']} · ${_fecha(c['fecha'])} · ${_dinero(c['total'])}'),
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
    setState(() => _lista = _service.cotizaciones());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cotizaciones')),
      body: FutureBuilder(
        future: _lista,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final porCliente = <String, List<Map<String, dynamic>>>{};
          for (final c in snap.data!) {
            (porCliente[c['cliente'] as String] ??= []).add(c);
          }
          if (porCliente.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                    'Todavía no hay cotizaciones. Arma el carrito y toca "Guardar cotización".',
                    textAlign: TextAlign.center),
              ),
            );
          }
          return ListView(padding: const EdgeInsets.all(12), children: [
            for (final MapEntry(key: cliente, value: cots)
                in porCliente.entries)
              Card(
                child: ExpansionTile(
                  title: Text(cliente,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '${cots.length} ${cots.length == 1 ? 'cotización' : 'cotizaciones'} · última ${_fecha(cots.first['fecha'])}'),
                  children: [for (final c in cots) _cotizacion(c)],
                ),
              ),
          ]);
        },
      ),
    );
  }

  Widget _cotizacion(Map<String, dynamic> c) {
    final items = c['items'] as List;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(),
        Row(children: [
          Text(_fecha(c['fecha']),
              style: const TextStyle(fontWeight: FontWeight.bold)),
          const Spacer(),
          Text(_dinero(c['total']),
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Borrar cotización',
            onPressed: () => _borrar(c),
          ),
        ]),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Expanded(child: Text('${i['cant']} × ${i['nombre']}')),
              Text(_dinero(i['precio'] * i['cant'])),
            ]),
          ),
      ]),
    );
  }
}
