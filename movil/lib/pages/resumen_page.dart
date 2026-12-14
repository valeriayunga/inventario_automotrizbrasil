import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/cuentas.dart';
import '../services/inventario_service.dart';
import 'por_cobrar_page.dart' show dinero;

// Resumen con gráficas en fondo oscuro (estilo de la imagen que pidió la usuaria).
const _fondo = Color(0xFF17171C);
const _tarjeta = Color(0xFF24242B);
const _gris = Color(0xFF9A9AA5);
const _degradados = [
  [Color(0xFF12C2C9), Color(0xFF0B8FA3)], // turquesa
  [Color(0xFFFF2E7E), Color(0xFFFF8A3D)], // rosado a naranja
  [Color(0xFF9B5CF6), Color(0xFFE040FB)], // morado
  [Color(0xFFFF6A3D), Color(0xFFFFB03A)], // naranja
];

class _Datos {
  final int productos, agotados, bajos;
  final List<MapEntry<String, int>> porMarca;
  final List<MapEntry<String, int>> ventasPorMes; // últimos 6 meses, unidades
  final double porCobrar;
  final int deudores, cotizaciones;
  _Datos(this.productos, this.agotados, this.bajos, this.porMarca,
      this.ventasPorMes, this.porCobrar, this.deudores, this.cotizaciones);
}

class ResumenPage extends StatefulWidget {
  const ResumenPage({super.key});

  @override
  State<ResumenPage> createState() => _ResumenPageState();
}

class _ResumenPageState extends State<ResumenPage> {
  final _service = InventarioService();
  late Future<_Datos> _datos = _cargar();

  Future<_Datos> _cargar() async {
    final hoy = DateTime.now();
    final inicio = DateTime(hoy.year, hoy.month - 5);
    final [productos, ventas, deudas, cotizaciones] = await Future.wait([
      _service.productosResumen(),
      _service.ventasDesde(inicio),
      _service.deudas(),
      _service.cotizaciones(),
    ]);
    // Mismos cortes que el Dashboard web: agotado <= 0, bajo de 1 a 3.
    final stocks = [for (final p in productos) (p['stock'] as num? ?? 0)];
    final porMes = {
      for (var i = 0; i < 6; i++)
        meses[DateTime(inicio.year, inicio.month + i).month - 1]
            .substring(0, 3): 0
    };
    for (final v in ventas) {
      final f = DateTime.parse(v['fecha']).toLocal();
      final k = meses[f.month - 1].substring(0, 3);
      if (porMes.containsKey(k)) {
        porMes[k] = porMes[k]! + (v['cantidad'] as int);
      }
    }
    return _Datos(
      productos.length,
      stocks.where((s) => s <= 0).length,
      stocks.where((s) => s >= 1 && s <= 3).length,
      contar([
        for (final p in productos)
          ...marcasCarro(List<String>.from(p['etiquetas'] ?? []))
      ]).where((e) => e.key != 'Sin marca').take(8).toList(),
      porMes.entries.toList(),
      deudas.fold(0.0, (s, d) => s + (d['debe'] as num)),
      deudas.length,
      cotizaciones.length,
    );
  }

  Future<void> _actualizar() async {
    setState(() => _datos = _cargar());
    await _datos;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondo,
      appBar: AppBar(
        backgroundColor: _fondo,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('RESUMEN',
            style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold)),
      ),
      body: RefreshIndicator(
        onRefresh: _actualizar,
        child: FutureBuilder(
          future: _datos,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(padding: const EdgeInsets.all(16), children: [
                Text('Error al consultar: ${snap.error}',
                    style: const TextStyle(color: Colors.redAccent)),
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return _graficas(snap.data!);
          },
        ),
      ),
    );
  }

  // Las gráficas, aparte de la carga de datos.
  Widget _graficas(_Datos d) {
    final conStock = d.productos - d.agotados - d.bajos;
    double pct(int n) => d.productos == 0 ? 0.0 : n / d.productos;
    return ListView(padding: const EdgeInsets.all(12), children: [
      _seccion(
          'INVENTARIO · ${d.productos} repuestos',
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _Dona(pct(conStock), _degradados[0], 'Con stock', conStock),
            _Dona(pct(d.bajos), _degradados[3], 'Stock bajo', d.bajos),
            _Dona(pct(d.agotados), _degradados[1], 'Agotados', d.agotados),
          ])),
      _seccion('REPUESTOS POR MARCA DE CARRO', _Barras(d.porMarca)),
      _seccion(
          'VENTAS POR MES (unidades)', _Barras(d.ventasPorMes, capsula: true)),
      _seccion(
          'DINERO',
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            _Circulo(Icons.account_balance_wallet, dinero(d.porCobrar),
                'Por cobrar', _degradados[1]),
            _Circulo(Icons.person, '${d.deudores}', 'Clientes deben',
                _degradados[2]),
            _Circulo(Icons.receipt_long, '${d.cotizaciones}', 'Cotizaciones',
                _degradados[0]),
          ])),
    ]);
  }

  Widget _seccion(String titulo, Widget contenido) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _tarjeta, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1)),
          const SizedBox(height: 16),
          contenido,
        ]),
      );
}

// Anillo con el porcentaje adentro y la cantidad debajo.
class _Dona extends StatelessWidget {
  final double valor; // 0 a 1
  final List<Color> colores;
  final String titulo;
  final int cantidad;
  const _Dona(this.valor, this.colores, this.titulo, this.cantidad);

  @override
  Widget build(BuildContext context) => Column(children: [
        SizedBox(
          width: 84,
          height: 84,
          child: CustomPaint(
            painter: _Anillo(valor, colores),
            child: Center(
                child: Text('${(valor * 100).round()}%',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold))),
          ),
        ),
        const SizedBox(height: 8),
        Text(titulo, style: const TextStyle(color: _gris, fontSize: 12)),
        Text('$cantidad',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold)),
      ]);
}

class _Anillo extends CustomPainter {
  final double valor;
  final List<Color> colores;
  _Anillo(this.valor, this.colores);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
        r, 0, 2 * pi, false, pincel..color = const Color(0xFF3A3A44));
    if (valor <= 0) return;
    canvas.drawArc(
        r,
        -pi / 2,
        2 * pi * valor.clamp(0.0, 1.0),
        false,
        pincel
          ..shader = SweepGradient(
                  colors: colores, transform: const GradientRotation(-pi / 2))
              .createShader(r));
  }

  @override
  bool shouldRepaint(_Anillo old) => old.valor != valor;
}

// Barras verticales con degradado, el número arriba y el nombre abajo.
// capsula: barras redondas como píldoras (para los meses).
class _Barras extends StatelessWidget {
  final List<MapEntry<String, int>> datos;
  final bool capsula;
  const _Barras(this.datos, {this.capsula = false});

  @override
  Widget build(BuildContext context) {
    if (datos.isEmpty) {
      return const Text('Sin datos todavía.', style: TextStyle(color: _gris));
    }
    final maximo = max(1, datos.map((e) => e.value).reduce(max));
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (n, e) in datos.indexed)
            Expanded(
              child:
                  Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('${e.value}',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Container(
                  width: capsula ? 22 : 14,
                  height: max(capsula ? 22 : 4, 130 * e.value / maximo),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(capsula ? 11 : 4),
                    gradient: e.value == 0
                        ? null
                        : LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: _degradados[n % _degradados.length]),
                    color: e.value == 0 ? const Color(0xFF3A3A44) : null,
                  ),
                ),
                const SizedBox(height: 6),
                Text(e.key,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _gris, fontSize: 10)),
              ]),
            ),
        ],
      ),
    );
  }
}

// Círculo de color con ícono, el valor y su nombre debajo.
class _Circulo extends StatelessWidget {
  final IconData icono;
  final String valor, titulo;
  final List<Color> colores;
  const _Circulo(this.icono, this.valor, this.titulo, this.colores);

  @override
  Widget build(BuildContext context) => Column(children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: colores)),
          child: Icon(icono, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(valor,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        Text(titulo, style: const TextStyle(color: _gris, fontSize: 11)),
      ]);
}
