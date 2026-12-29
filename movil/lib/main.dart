import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/posicion.dart';
import 'models/ubicacion.dart';
import 'models/filtros.dart';
import 'models/carrito.dart';
import 'models/producto.dart';
import 'services/inventario_service.dart';
import 'pages/detalle_producto_page.dart';
import 'pages/cotizaciones_page.dart';
import 'pages/por_cobrar_page.dart';
import 'pages/carrito_page.dart';
import 'pages/escaner_page.dart';
import 'pages/login_page.dart';
import 'pages/resumen_page.dart';
import 'pages/sin_resultados.dart';
import 'pages/clientes_page.dart';
import 'pages/ubicacion_page.dart';
import 'pages/filtros_page.dart';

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

// Tema de toda la app (aparte para poder verlo en pruebas sin Supabase).
final tema = ThemeData(
  colorSchemeSeed: Colors.blueGrey,
  useMaterial3: true,
  // Fondo claro y tarjetas blancas con borde fino, sin sombra (igual que la web): resaltan los colores de las etiquetas.
  scaffoldBackgroundColor: const Color(0xFFF4F6FB),
  appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFFF4F6FB), scrolledUnderElevation: 0),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
    ),
  ),
  // Botones redondeados, iguales en toda la app.
  filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
  outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
  // Barra de abajo: la pestaña abierta en morado (como el menú de la web), ícono relleno y texto en negrita.
  navigationBarTheme: NavigationBarThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 3,
    shadowColor: Colors.black26,
    height: 72,
    labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    indicatorColor: _morado,
    iconTheme: WidgetStateProperty.resolveWith((e) => IconThemeData(
        size: 26,
        color: e.contains(WidgetState.selected)
            ? Colors.white
            : const Color(0xFF64748B))),
    labelTextStyle: WidgetStateProperty.resolveWith((e) =>
        e.contains(WidgetState.selected)
            ? const TextStyle(
                fontSize: 11, fontWeight: FontWeight.w800, color: _morado)
            : const TextStyle(fontSize: 10.5, color: Color(0xFF64748B))),
  ),
);

class InventarioApp extends StatelessWidget {
  const InventarioApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Inventario Almacén',
      debugShowCheckedModeBanner: false,
      theme: tema,
      home: StreamBuilder<AuthState>(
        stream: Supabase.instance.client.auth.onAuthStateChange,
        builder: (context, _) =>
            Supabase.instance.client.auth.currentSession == null
                ? const LoginPage()
                : const InicioPage(),
      ),
    );
  }
}

const _morado = Color(0xFF4F46E5); // el --brand de la web

// Ícono del carrito con la cantidad de unidades encima.
Widget _conCarrito(IconData icono) => ValueListenableBuilder(
      valueListenable: carrito,
      builder: (_, items, __) => Badge(
        isLabelVisible: items.isNotEmpty,
        label: Text('${unidades(items)}'),
        child: Icon(icono),
      ),
    );

class InicioPage extends StatefulWidget {
  const InicioPage({super.key});

  @override
  State<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends State<InicioPage> {
  // 0 Buscar, 1 Clientes, 2 Ubicación, 3 Resumen; 4 a 6 se abren desde "Más".
  int _pestana = 0;
  int _visitas =
      0; // Cotizaciones y Por cobrar se recargan cada vez que se abren

  @override
  void initState() {
    super.initState();
    verEnMapa.addListener(_alMapa);
  }

  @override
  void dispose() {
    verEnMapa.removeListener(_alMapa);
    super.dispose();
  }

  void _alMapa() {
    if (verEnMapa.value != null) _elegir(2);
  }

  void _elegir(int i) {
    setState(() {
      _pestana = i;
      _visitas++;
    });
  }

  // "Más": las páginas que se usan poco, en una hoja que sube desde abajo.
  Future<void> _mas() async {
    final i = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (n, icono, texto) in [
            (4, _conCarrito(Icons.shopping_cart_outlined), 'Carrito'),
            (5, const Icon(Icons.receipt_long_outlined), 'Cotizaciones'),
            (
              6,
              const Icon(Icons.account_balance_wallet_outlined),
              'Por cobrar'
            ),
          ])
            ListTile(
              minTileHeight: 64,
              leading: icono,
              title: Text(texto,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              selected: _pestana == n,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(c, n),
            ),
        ]),
      ),
    );
    if (i != null) _elegir(i);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _pestana,
        children: [
          const ConsultaInventarioPage(),
          const ClientesPage(),
          const UbicacionPage(),
          const ResumenPage(),
          const CarritoPage(),
          CotizacionesPage(key: ValueKey('c$_visitas')),
          PorCobrarPage(key: ValueKey('p$_visitas')),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana > 4 ? 4 : _pestana,
        onDestinationSelected: (i) => i == 4 ? _mas() : _elegir(i),
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.search_rounded),
              selectedIcon: Icon(Icons.manage_search_rounded),
              label: 'Buscar'),
          const NavigationDestination(
              icon: Icon(Icons.people_outline_rounded),
              selectedIcon: Icon(Icons.people_rounded),
              label: 'Clientes'),
          const NavigationDestination(
              icon: Icon(Icons.location_on_outlined),
              selectedIcon: Icon(Icons.location_on_rounded),
              label: 'Ubicación'),
          const NavigationDestination(
              icon: Icon(Icons.insert_chart_outlined_rounded),
              selectedIcon: Icon(Icons.insert_chart_rounded),
              label: 'Resumen'),
          // El número del carrito se ve también aquí, para no olvidarlo.
          NavigationDestination(
            icon: _conCarrito(Icons.more_horiz_rounded),
            selectedIcon: _conCarrito(Icons.more_horiz_rounded),
            label: 'Más',
          ),
        ],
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
  int _turno = 0; // solo vale la última búsqueda; una vieja puede llegar tarde

  List<Producto> _productos = [];
  Map<String, List<String>> _filtros = {};
  Map<String, String> _elegidos =
      {}; // grupo -> opción, ej. {'carro': 'Scania'}
  final _verDescuento = <String>{}; // códigos con el descuento a la vista
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarProductos('');
    // Si falla, la búsqueda sigue funcionando; solo no aparecen los menús.
    _service.cargarFiltros().then((f) {
      if (mounted) setState(() => _filtros = f);
    }, onError: (_) {});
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
    final mio = ++_turno;
    setState(() {
      _cargando = true;
      _error = null;
    });

    try {
      final resultados = await _service.buscarProductos(
        query,
        etiquetas: [for (final e in _elegidos.entries) '${e.key}:${e.value}'],
      );
      if (!mounted || mio != _turno) return;
      setState(() {
        _productos = resultados;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted || mio != _turno) return;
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
      HapticFeedback.mediumImpact();
      _searchController.text = codigoLeido;
      setState(() {});
      await _cargarProductos(codigoLeido);
      // Si el código es de un solo repuesto, se abre su ficha directo.
      if (_productos.length == 1 && mounted) _abrirDetalle(0);
    }
  }

  Future<void> _abrirDetalle(int index) async {
    final editado = await Navigator.push<Producto>(
      context,
      MaterialPageRoute(
        builder: (_) => DetalleProductoPage(producto: _productos[index]),
      ),
    );
    if (editado != null && mounted) {
      setState(() => _productos[index] = editado);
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
                    IconButton(
                      icon: Badge(
                        isLabelVisible: _elegidos.isNotEmpty,
                        label: Text('${_elegidos.length}'),
                        child: const Icon(Icons.tune),
                      ),
                      tooltip: 'Filtros',
                      onPressed: _abrirFiltros,
                    ),
                  ],
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          // Solo con filtros puestos: muestra cuáles son y deja quitarlos con la X.
          if (_elegidos.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Row(
                spacing: 8,
                children: [
                  for (final e in _elegidos.entries)
                    InputChip(
                      label: Text(e.value),
                      onPressed: _abrirFiltros,
                      onDeleted: () => _filtrar({..._elegidos}..remove(e.key)),
                    ),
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

  void _filtrar(Map<String, String> elegidos) {
    setState(() => _elegidos = elegidos);
    _cargarProductos(_searchController.text);
  }

  Future<void> _abrirFiltros() async {
    final r = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
          builder: (_) => FiltrosPage(filtros: _filtros, elegidos: _elegidos)),
    );
    if (r != null && mounted) _filtrar(r);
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
      return const SinResultados(
          titulo: '¡No se encontró ese repuesto!',
          ayuda: 'Revisa cómo lo escribiste o quita los filtros.');
    }

    Widget tarjeta(int index) {
      final p = _productos[index];
      final sinStock = p.stock <= 0;

      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _abrirDetalle(index),
        child: Card(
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          if (p.ubicacion != null) ...[
                            const SizedBox(height: 4),
                            lineaUbicacion(p.ubicacion),
                          ],
                          if (posiciones(p.nombre).isNotEmpty ||
                              medida(p.nombre) != null) ...[
                            const SizedBox(height: 4),
                            chipsPosicion(p.nombre),
                          ],
                          if (carrosDe(p.etiquetas).isNotEmpty ||
                              deGrupo(p.etiquetas, 'marca').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            logosProducto(p.etiquetas),
                          ],
                          if (p.descripcion != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              p.descripcion!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                    // Precio grande en azul oscuro: se lee fácil (baja visión/dislexia). Igual que la web.
                    // Se achica solo si no cabe junto al descuento y el carrito (celular angosto).
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(TextSpan(children: [
                          const TextSpan(
                              text: 'Precio ',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w600)),
                          TextSpan(
                              text: '\$${p.precio1.toStringAsFixed(2)}',
                              style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1E40AF))),
                          if (p.precioCalculado)
                            const TextSpan(
                                text: ' calculado',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB45309))),
                        ])),
                      ),
                    ),
                    if (p.precio3 > 0)
                      TextButton(
                        style: TextButton.styleFrom(
                            foregroundColor: Colors.green.shade700),
                        onPressed: () => setState(() =>
                            _verDescuento.contains(p.codigo)
                                ? _verDescuento.remove(p.codigo)
                                : _verDescuento.add(p.codigo)),
                        child: Text(
                          _verDescuento.contains(p.codigo)
                              ? 'Descuento: \$${p.precio3.toStringAsFixed(2)}'
                              : 'Tiene descuento',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.add_shopping_cart),
                      tooltip: 'Agregar al carrito',
                      onPressed: () {
                        carrito.value = cambiar(carrito.value, p, 1);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(
                            content: Text('${p.nombre} agregado'),
                            duration: const Duration(seconds: 1),
                          ));
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _cargarProductos(_searchController.text),
      child: LayoutBuilder(builder: (context, c) {
        // tableta (pantalla ancha): tarjetas de 2 en 2
        final cols = c.maxWidth >= 600 ? 2 : 1;
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: (_productos.length / cols).ceil(),
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, fila) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = fila * cols; i < (fila + 1) * cols; i++)
                Expanded(
                  child: i < _productos.length ? tarjeta(i) : const SizedBox(),
                ),
            ],
          ),
        );
      }),
    );
  }
}
