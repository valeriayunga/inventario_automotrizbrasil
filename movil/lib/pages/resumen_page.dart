import 'package:material_ui/material_ui.dart';
import '../services/inventario_service.dart';

class ResumenPage extends StatefulWidget {
  const ResumenPage({super.key});

  @override
  State<ResumenPage> createState() => _ResumenPageState();
}

class _ResumenPageState extends State<ResumenPage> {
  final _service = InventarioService();
  late Future<List<int>> _conteos = _contar();

  // Mismos cortes que el Dashboard web: agotado <= 0, bajo de 1 a 3.
  Future<List<int>> _contar() => Future.wait([
        _service.contarProductos(),
        _service.contarProductos({'stock': 'lte.0'}),
        _service.contarProductos({'and': '(stock.gte.1,stock.lte.3)'}),
      ]);

  Future<void> _actualizar() async {
    setState(() => _conteos = _contar());
    await _conteos;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Resumen')),
      body: RefreshIndicator(
        onRefresh: _actualizar,
        child: FutureBuilder(
          future: _conteos,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('Error al consultar: ${snap.error}',
                    style: const TextStyle(color: Colors.red)),
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final [productos, agotados, bajos] = snap.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _kpi('Productos', productos, Icons.inventory_2_outlined,
                    Colors.blueGrey),
                _kpi('Agotados', agotados, Icons.block, Colors.red),
                _kpi('Stock bajo (1 a 3)', bajos, Icons.warning_amber,
                    Colors.orange),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _kpi(String titulo, int valor, IconData icono, MaterialColor color) {
    return Card(
      color: color.shade50,
      child: ListTile(
        leading: Icon(icono, color: color.shade700, size: 32),
        title: Text(titulo),
        trailing: Text('$valor',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: color.shade900)),
      ),
    );
  }
}
