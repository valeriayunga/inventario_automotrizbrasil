import 'package:material_ui/material_ui.dart';
import '../models/carrito.dart';
import '../services/inventario_service.dart';
import 'envio_page.dart';
import 'sin_resultados.dart';

// Clientes y proveedores, como la web: botones Todos / Clientes / Proveedores. Sin buscar se ven 6 clientes
// de fuera de Loja (a los que se les envía), o todos los proveedores. Cada uno tiene su botón para la
// etiqueta de la encomienda (al proveedor, para devolverle repuestos, con su RUC entero).
class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

const _maxSinBuscar = 6;

bool fueraDeLoja(Map<String, dynamic> c) {
  final ciudad = (c['ciudad'] as String? ?? '').trim().toUpperCase();
  return ciudad.isNotEmpty && ciudad != 'LOJA';
}

class _ClientesPageState extends State<ClientesPage> {
  final _service = InventarioService();
  late final _lista =
      Future.wait([_service.clientes(), _service.proveedores()]);
  String _ver = 'todos'; // todos, clientes o proveedores
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Clientes y proveedores'), centerTitle: false),
      body: FutureBuilder(
        future: _lista,
        builder: (context, s) {
          if (s.hasError) {
            return Center(
                child: Text('No se pudo cargar los clientes: ${s.error}'));
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final [clientes, proveedores] = s.data!;
          final donde = switch (_ver) {
            'clientes' => clientes,
            'proveedores' => proveedores,
            _ => [...clientes, ...proveedores],
          };
          final texto = _q.text.trim();
          final vistos = texto.isNotEmpty
              ? buscarClientes(donde, texto, 60)
              : _ver == 'proveedores'
                  ? proveedores
                  : (clientes.where(fueraDeLoja).toList()
                        ..sort((a, b) => (a['ciudad'] as String)
                            .trim()
                            .compareTo((b['ciudad'] as String).trim())))
                      .take(_maxSinBuscar)
                      .toList();
          return Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Nombre, cédula, RUC o teléfono',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: texto.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(_q.clear)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SegmentedButton(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'todos', label: Text('Todos')),
                  ButtonSegment(value: 'clientes', label: Text('Clientes')),
                  ButtonSegment(
                      value: 'proveedores', label: Text('Proveedores')),
                ],
                selected: {_ver},
                onSelectionChanged: (v) => setState(() => _ver = v.first),
              ),
            ),
            Expanded(
              child: vistos.isEmpty && texto.isNotEmpty
                  ? SinResultados(
                      titulo: '¡No se encontró!',
                      ayuda:
                          'No hay nadie con "$texto". Revisa cómo lo escribiste.')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [for (final c in vistos) _tarjeta(c)],
                    ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _tarjeta(Map<String, dynamic> c) {
    final datos = [c['ruc'], c['telefono'], c['ciudad']]
        .whereType<String>()
        .where((t) => t.trim().isNotEmpty)
        .join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            if (c['proveedor'] == true)
              const Text('🚚 Proveedor',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB45309))),
            if (c['apodo'] != null)
              Text(c['apodo'],
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.deepPurple)),
            Text(c['nombre'],
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (datos.isNotEmpty)
              Text(datos, style: TextStyle(color: Colors.grey.shade700)),
            if (c['direccion'] != null)
              Text('🏠 ${c['direccion']}',
                  style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E)),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Etiqueta de envío'),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => EnvioPage(cliente: c))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
