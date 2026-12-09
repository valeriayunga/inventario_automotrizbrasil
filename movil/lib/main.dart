import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/filtros.dart';
import 'models/producto.dart';
import 'services/inventario_service.dart';
import 'pages/detalle_producto_page.dart';
import 'pages/escaner_page.dart';
import 'pages/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  // Guarda la sesión en el celular y la renueva sola: se inicia sesión una sola vez.
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(const InventarioApp());
}

class InventarioApp extends StatelessWidget {
  const InventarioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Inventario Almacén',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blueGrey,
        useMaterial3: true,
      ),
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, _) =>
            Supabase.instance.client.auth.currentSession == null
                ? const LoginPage()
                : const ConsultaInventarioPage(),
      ),
    );
  }
}

class ConsultaInventarioPage extends StatefulWidget {
  const ConsultaInventarioPage({super.key});

  @override
  State<ConsultaInventarioPage> createState() => _ConsultaInventarioPageState();
}

class _ConsultaInventarioPageState extends State<ConsultaInventarioPage> {
  final _service = InventarioService();
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<Producto> _productos = [];
  String? _carro, _sistema, _tipo;
  bool _conStock = false;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarProductos('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String texto) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _cargarProductos(texto);
    });
  }

  Future<void> _cargarProductos(String query) async {
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final resultados = await _service.buscarProductos(
        query,
        patrones: [
          if (_carro != null) carros[_carro]!,
          if (_sistema != null) sistemas[_sistema]!,
          if (_tipo != null) tipos[_tipo]!,
        ],
        conStock: _conStock,
      );
      if (!mounted) return;
      setState(() {
        _productos = resultados;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error al consultar inventario: $e';
        _cargando = false;
      });
    }
  }

  Future<void> _abrirEscaner() async {
    final codigoLeido = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const EscanerPage()),
    );

    if (codigoLeido != null && codigoLeido.isNotEmpty && mounted) {
      _searchController.text = codigoLeido;
      setState(() {});
      _cargarProductos(codigoLeido);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Consulta de Repuestos'),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Buscar por código (ej. 00412) o nombre...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_searchController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          _cargarProductos('');
                        },
                      ),
                    IconButton(
                      icon: const Icon(Icons.qr_code_scanner),
                      tooltip: 'Escanear código',
                      onPressed: _abrirEscaner,
                    ),
                  ],
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Con stock'),
                  selected: _conStock,
                  onSelected: (v) => _filtrar(() => _conStock = v),
                ),
                _menuFiltro('Carro', carros, _carro,
                    (v) => _filtrar(() => _carro = v)),
                _menuFiltro('Sistema', sistemas, _sistema,
                    (v) => _filtrar(() => _sistema = v)),
                _menuFiltro('Tipo', tipos, _tipo,
                    (v) => _filtrar(() => _tipo = v)),
              ],
            ),
          ),
          Expanded(
            child: _buildContenido(),
          ),
        ],
      ),
    );
  }

  void _filtrar(VoidCallback cambio) {
    setState(cambio);
    _cargarProductos(_searchController.text);
  }

  // Botón que abre la lista de opciones; con una elegida muestra una X para quitarla.
  Widget _menuFiltro(String titulo, Map<String, String> opciones,
      String? actual, ValueChanged<String?> alElegir) {
    return PopupMenuButton<String>(
      tooltip: 'Filtrar por $titulo',
      onSelected: (v) => alElegir(v.isEmpty ? null : v),
      itemBuilder: (_) => [
        const PopupMenuItem(value: '', child: Text('Todos')),
        for (final o in opciones.keys)
          CheckedPopupMenuItem(value: o, checked: o == actual, child: Text(o)),
      ],
      child: InputChip(
        label: Text(actual ?? '$titulo ▾'),
        selected: actual != null,
        showCheckmark: false,
        onDeleted: actual == null ? null : () => alElegir(null),
      ),
    );
  }

  Widget _buildContenido() {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(_error!, style: const TextStyle(color: Colors.red)),
        ),
      );
    }

    if (_productos.isEmpty) {
      return const Center(child: Text('No se encontraron repuestos.'));
    }

    return RefreshIndicator(
      onRefresh: () => _cargarProductos(_searchController.text),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: _productos.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final p = _productos[index];
          final sinStock = p.stock <= 0;

          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final editado = await Navigator.push<Producto>(
                context,
                MaterialPageRoute(
                  builder: (_) => DetalleProductoPage(producto: p),
                ),
              );
              if (editado != null && mounted) {
                setState(() {
                  _productos[index] = editado;
                });
              }
            },
            child: Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 64,
                            height: 64,
                            color: Colors.blueGrey.shade50,
                            child: p.imagenUrl != null
                                ? Image.network(
                                    p.imagenUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.build_circle_outlined,
                                      color: Colors.blueGrey.shade400,
                                      size: 32,
                                    ),
                                  )
                                : Icon(
                                    Icons.build_circle_outlined,
                                    color: Colors.blueGrey.shade400,
                                    size: 32,
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.blueGrey.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'Cód: ${p.codigo}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: sinStock
                                          ? Colors.red.shade100
                                          : Colors.green.shade100,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Stock: ${p.stock}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: sinStock
                                            ? Colors.red.shade900
                                            : Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                p.nombre,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (p.descripcion != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  p.descripcion!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Precio: \$${p.precio1.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (p.precio3 > 0)
                          Chip(
                            label: const Text('Tiene descuento'),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.orange.shade100,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
