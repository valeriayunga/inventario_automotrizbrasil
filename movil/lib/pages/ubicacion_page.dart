import 'dart:math';
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/producto.dart';
import '../models/ubicacion.dart';
import '../services/inventario_service.dart';
import 'detalle_producto_page.dart';
import 'sin_resultados.dart';

const _morado = Color(0xFF4F46E5);
const _moradoSuave = Color(0xFFEEF2FF);
const _verde = Color(0xFF0D9488); // lado de atrás, igual que la web
const _verdeSuave = Color(0xFFCCFBF1);

// Mapa del local, igual que la página Ubicación de la web (web/src/pages/Ubicacion.jsx):
// busca un repuesto y se pinta dónde está; o toca un lugar, el nivel y el lado para ver qué hay ahí.
// Con un repuesto elegido se puede cambiar su ubicación (toca el lugar, nivel, lado y Guardar).
// inicial: el repuesto que viene de su ficha ("Ver en el mapa").
// La ficha pone aquí el repuesto para verlo en el mapa; InicioPage abre la pestaña Ubicación.
final verEnMapa = ValueNotifier<Producto?>(null);

class UbicacionPage extends StatefulWidget {
  final Producto? inicial;
  const UbicacionPage({super.key, this.inicial});

  @override
  State<UbicacionPage> createState() => _UbicacionPageState();
}

class _UbicacionPageState extends State<UbicacionPage> {
  final _service = InventarioService();
  final _q = TextEditingController();
  Timer? _espera;
  List<Producto>? _resultados; // null = no se ha buscado
  Producto? _producto;
  Lugar? _lugar;
  int? _nivel;
  String? _lado;
  List<Producto>? _enLugar;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.inicial != null) _elegir(widget.inicial!);
    verEnMapa.addListener(_desdeFicha);
  }

  void _desdeFicha() {
    if (verEnMapa.value != null) _elegir(verEnMapa.value!);
  }

  @override
  void dispose() {
    verEnMapa.removeListener(_desdeFicha);
    _espera?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _buscar(String texto) {
    _espera?.cancel();
    if (texto.trim().isEmpty) return setState(() => _resultados = null);
    _espera = Timer(const Duration(milliseconds: 300), () async {
      try {
        final r = await _service.buscarProductos(texto);
        // Si ya se escribió otra cosa, esta respuesta llegó tarde y no cuenta.
        if (mounted && texto == _q.text) {
          setState(() => _resultados = r.take(12).toList());
        }
      } catch (e) {
        if (mounted && texto == _q.text) setState(() => _error = '$e');
      }
    });
  }

  void _elegir(Producto p) {
    final (lugar, nivel, lado) = separar(p.ubicacion);
    setState(() {
      _producto = p;
      _lugar = lugar;
      _nivel = nivel;
      _lado = lado;
      _enLugar = null;
      _resultados = null;
      _q.clear();
    });
  }

  Future<void> _tocar(Lugar l) async {
    setState(() {
      _lugar = l;
      _nivel = null;
      _lado = null;
      _enLugar = null;
    });
    if (_producto != null) return;
    try {
      final r = await _service.productosEn(l.id);
      if (mounted && _lugar == l) setState(() => _enLugar = r);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  // La ubicación queda completa cuando se eligió el nivel (y el lado, si el estante tiene lados).
  String? get _nueva {
    final l = _lugar;
    if (l == null) return null;
    if (l.niveles > 0 &&
        (_nivel == null || (l.lados != null && _lado == null))) {
      return null;
    }
    return juntar(l.id, _nivel, _lado);
  }

  Future<void> _guardar() async {
    final u = _nueva!;
    try {
      await _service.guardarUbicacion(_producto!.codigo, u);
      if (!mounted) return;
      setState(() => _producto = _producto!.copyWith(ubicacion: u));
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Guardado: ${textoUbicacion(u)}')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
      }
    }
  }

  Future<void> _ficha(Producto p) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => DetalleProductoPage(producto: p)));

  @override
  Widget build(BuildContext context) {
    final l = _lugar;
    return Scaffold(
      appBar: AppBar(title: const Text('Ubicación'), centerTitle: false),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        children: [
          TextField(
            controller: _q,
            onChanged: _buscar,
            decoration: InputDecoration(
              hintText: '¿Qué repuesto buscas? Nombre o código…',
              prefixIcon: const Icon(Icons.search),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (_resultados != null && _resultados!.isEmpty)
            const SinResultados(
                titulo: '¡No se encontró ese repuesto!',
                ayuda: 'Revisa cómo lo escribiste.'),
          for (final p in _resultados ?? <Producto>[])
            _Fila(p, () => _elegir(p)),
          if (_producto != null) _elegido(_producto!),
          const SizedBox(height: 12),
          _Mapa(elegido: l?.id, alTocar: _tocar),
          if (l == null && _producto == null)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                  'Busca un repuesto para ver dónde está, o toca un lugar del mapa para ver qué hay ahí.',
                  style: TextStyle(color: Colors.black54)),
            ),
          if (l != null) ...[
            const SizedBox(height: 16),
            Text(l.nombre,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            if (l.palet) _Palet(l.id),
            if (l.lados != null && _lado != null) _vista(l),
            if (l.niveles > 0)
              _Estante(
                niveles: l.niveles,
                madera: l.id == 'MA',
                atras: l.lados != null && _lado == 'A',
                nivel: _nivel,
                alElegir: (n) =>
                    setState(() => _nivel = n == _nivel ? null : n),
              ),
            if (l.lados != null) _lados(l),
            if (_producto != null &&
                _nueva != null &&
                _nueva != _producto!.ubicacion)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.save_outlined),
                    label: Text('Guardar aquí: ${textoUbicacion(_nueva)}'),
                    onPressed: _guardar,
                  ),
                ),
              ),
            if (_producto == null) ..._lista(),
          ],
        ],
      ),
    );
  }

  Widget _elegido(Producto p) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Row(children: [
                Expanded(
                  child: Text(p.nombre,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _producto = null;
                    _lugar = null;
                  }),
                ),
              ]),
              Text('${p.codigo} · Stock ${p.stock}',
                  style: const TextStyle(color: Colors.black54)),
              p.ubicacion == null
                  ? const Text(
                      'Todavía no tiene ubicación. Toca en el mapa dónde está.',
                      style: TextStyle(
                          color: Color(0xFFB45309),
                          fontWeight: FontWeight.w600))
                  : recuadroUbicacion(p.ubicacion!),
              OutlinedButton.icon(
                icon: const Icon(Icons.article_outlined),
                label: const Text('Ver ficha'),
                onPressed: () => _ficha(p),
              ),
            ],
          ),
        ),
      );

  Widget _vista(Lugar l) {
    final atras = _lado == 'A';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
          color: atras ? _verdeSuave : _moradoSuave,
          borderRadius: BorderRadius.circular(8)),
      child: Text(
        atras
            ? '🔄 Visto desde atrás (dando la vuelta)'
            : '👀 Visto de frente (${l.lados})',
        textAlign: TextAlign.center,
        style: TextStyle(
            fontWeight: FontWeight.w700,
            color: atras ? const Color(0xFF0F766E) : _morado),
      ),
    );
  }

  Widget _lados(Lugar l) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(spacing: 8, children: [
          for (final (k, t, c) in [
            ('F', 'Frente (${l.lados})', _morado),
            ('A', 'Atrás (dando la vuelta)', _verde)
          ])
            Expanded(
              child: _lado == k
                  ? FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: c,
                          padding: const EdgeInsets.all(12)),
                      onPressed: () => setState(() => _lado = null),
                      child: Text(t, textAlign: TextAlign.center))
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.all(12)),
                      onPressed: () => setState(() => _lado = k),
                      child: Text(t, textAlign: TextAlign.center)),
            ),
        ]),
      );

  // La lista sale recién con el nivel (y el lado) elegidos; los guardados sin lado salen en los dos.
  List<Widget> _lista() {
    if (_enLugar == null) {
      return [
        const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()))
      ];
    }
    if (_nueva == null) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(
              'Toca el nivel${_lugar!.lados != null ? ' y si es frente o atrás' : ''} para ver qué repuestos hay.',
              style: const TextStyle(color: Colors.black54)),
        )
      ];
    }
    final aqui = _enLugar!.where((p) {
      final (_, n, lado) = separar(p.ubicacion);
      return (_nivel == null || n == _nivel) &&
          (_lado == null || lado == null || lado == _lado);
    }).toList();
    if (aqui.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text('Todavía no hay repuestos guardados aquí.',
              style: TextStyle(color: Colors.black54)),
        )
      ];
    }
    return [
      const SizedBox(height: 12),
      for (final p in aqui) _Fila(p, () => _ficha(p)),
    ];
  }
}

// Repuesto con su foto chiquita, el código y dónde está.
class _Fila extends StatelessWidget {
  final Producto p;
  final VoidCallback alTocar;
  const _Fila(this.p, this.alTocar);

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 6),
        child: ListTile(
          onTap: alTocar,
          leading: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              width: 48,
              height: 48,
              child: p.imagenUrl == null
                  ? const ColoredBox(
                      color: Color(0xFFF1F5F9),
                      child: Icon(Icons.inventory_2_outlined,
                          color: Colors.black38))
                  : Image.network(p.imagenUrl!,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.inventory_2_outlined)),
            ),
          ),
          title: Text(p.nombre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14)),
          subtitle: Text(
              '${p.codigo} · ${textoUbicacion(p.ubicacion) ?? 'sin ubicación'}',
              style: const TextStyle(fontSize: 12)),
        ),
      );
}

// Mapa del local visto desde arriba (100 x 106, la entrada abajo), dibujado con los mismos números de la web.
class _Mapa extends StatelessWidget {
  final String? elegido;
  final void Function(Lugar) alTocar;
  const _Mapa({required this.elegido, required this.alTocar});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 100 / 106,
        child: LayoutBuilder(
          builder: (_, c) => GestureDetector(
            onTapUp: (d) {
              final e = c.maxWidth / 100;
              final x = d.localPosition.dx / e, y = d.localPosition.dy / e;
              // Con un margen de 1.5 para que los estantes delgados se puedan tocar con el dedo.
              for (final l in lugares) {
                if (x >= l.x - 1.5 &&
                    x <= l.x + l.w + 1.5 &&
                    y >= l.y - 1.5 &&
                    y <= l.y + l.h + 1.5) {
                  return alTocar(l);
                }
              }
            },
            child: CustomPaint(painter: _PintorMapa(elegido)),
          ),
        ),
      );
}

class _PintorMapa extends CustomPainter {
  final String? elegido;
  _PintorMapa(this.elegido);

  @override
  void paint(Canvas canvas, Size size) {
    final e = size.width / 100;
    Rect r(double x, double y, double w, double h) =>
        Rect.fromLTWH(x * e, y * e, w * e, h * e);
    void texto(String t, Offset centro, double tam, Color color,
        {bool vertical = false, FontWeight peso = FontWeight.w700}) {
      final tp = TextPainter(
        text: TextSpan(
            text: t,
            style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: tam,
                color: color,
                fontWeight: peso)),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(centro.dx, centro.dy);
      if (vertical) canvas.rotate(-1.5708);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    canvas.drawRRect(
        RRect.fromRectAndRadius(r(0, 0, 100, 106), const Radius.circular(8)),
        Paint()..color = Colors.white);
    canvas.drawRRect(
        RRect.fromRectAndRadius(r(60, 0.5, 38, 10.5), Radius.circular(e)),
        Paint()
          ..color = const Color(0xFF94A3B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    texto('Cuarto del fondo', Offset(61 * e + 30, 2.2 * e), 2.2 * e,
        Colors.black54,
        peso: FontWeight.w400);
    for (final l in lugares) {
      final si = l.id == elegido;
      final rr = RRect.fromRectAndRadius(
          r(l.x, l.y, l.w, l.h), Radius.circular(0.8 * e));
      canvas.drawRRect(
          rr,
          Paint()
            ..color = si
                ? _morado
                : l.palet
                    ? const Color(0xFFF5E6CC)
                    : const Color(0xFFE2E8F0));
      canvas.drawRRect(
          rr,
          Paint()
            ..color = si ? _morado : const Color(0xFF94A3B8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1);
      final vertical = l.h > l.w * 2 && l.corto.length > 2;
      texto(
          l.corto,
          Offset((l.x + l.w / 2) * e, (l.y + l.h / 2) * e),
          min(l.corto.length > 2 ? 2.4 : 3.2, l.h) * e,
          si ? Colors.white : const Color(0xFF1E293B),
          vertical: vertical);
    }
    canvas.drawPath(
        Path()
          ..moveTo(32 * e, 105 * e)
          ..lineTo(32 * e, 89 * e)
          ..lineTo(95 * e, 89 * e),
        Paint()
          ..color = const Color(0xFF475569)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    texto('▲ Entrada', Offset(63 * e, 95 * e), 3 * e, Colors.black54);
  }

  @override
  bool shouldRepaint(_PintorMapa old) => old.elegido != elegido;
}

// Estante dibujado como el real: parantes a los lados, una bandeja bajo cada nivel; nivel 1 abajo.
// Atrás: más oscuro y en verde azulado. El de madera, en café. Igual que la web.
class _Estante extends StatelessWidget {
  final int niveles;
  final bool madera, atras;
  final int? nivel;
  final void Function(int) alElegir;
  const _Estante(
      {required this.niveles,
      required this.madera,
      required this.atras,
      required this.nivel,
      required this.alElegir});

  @override
  Widget build(BuildContext context) {
    final parante = madera ? const Color(0xFFA47148) : const Color(0xFFB6BEC9);
    final bandeja = madera ? const Color(0xFF8B5A2B) : const Color(0xFFA3AAB5);
    final color = atras ? _verde : _morado;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      decoration: BoxDecoration(
        color: parante,
        borderRadius: BorderRadius.circular(3),
        border: Border(top: BorderSide(color: bandeja, width: 8)),
      ),
      child: Column(children: [
        for (var n = niveles; n >= 1; n--)
          InkWell(
            onTap: () => alElegir(n),
            child: Container(
              height: 50,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              alignment: Alignment.bottomLeft,
              decoration: BoxDecoration(
                color: n == nivel
                    ? (atras ? _verdeSuave : _moradoSuave)
                    : (atras
                        ? const Color(0xFFDFE4EC)
                        : const Color(0xFFF1F4F8)),
                border: Border(
                    bottom: BorderSide(
                        color: n == nivel ? color : bandeja, width: 9)),
              ),
              child: Text(
                '${n == nivel ? '📦 ' : ''}Nivel $n${n == 1 ? ' (abajo)' : ''}',
                style: TextStyle(
                    fontSize: 15,
                    color: n == nivel ? color : Colors.black54,
                    fontWeight: n == nivel ? FontWeight.w800 : FontWeight.w500),
              ),
            ),
          ),
      ]),
    );
  }
}

// Palet de madera con lo que hay encima: pulmones (PU) u hojas (HO), igual que la web.
class _Palet extends StatelessWidget {
  final String id;
  const _Palet(this.id);

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 2.2,
        child: CustomPaint(painter: _PintorPalet(id)),
      );
}

class _PintorPalet extends CustomPainter {
  final String id;
  _PintorPalet(this.id);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final madera = Paint()..color = const Color(0xFFD4A86A);
    final oscura = Paint()..color = const Color(0xFFB98A4E);
    // Tablas de arriba en perspectiva (más angostas atrás) y los tacos abajo.
    final arriba = h * 0.52, abajo = h * 0.80;
    for (var i = 0; i < 5; i++) {
      final t = arriba + (abajo - arriba) * i / 5;
      final m = w * 0.06 * (1 - i / 5);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(m, t, w - 2 * m, (abajo - arriba) / 5 - 2),
              const Radius.circular(2)),
          i.isEven ? madera : oscura);
    }
    for (final x in [0.0, 0.44, 0.88]) {
      canvas.drawRect(Rect.fromLTWH(w * x, abajo, w * 0.12, h * 0.14), oscura);
    }
    canvas.drawRect(Rect.fromLTWH(0, h * 0.94, w, h * 0.06), madera);

    if (id == 'PU') {
      // Tres pulmones de freno: dos tapas, abrazadera gris y la varilla arriba.
      for (final cx in [0.2, 0.5, 0.8]) {
        final x = w * cx, base = arriba + (abajo - arriba) * 0.5;
        final r = h * 0.17;
        canvas.drawRect(
            Rect.fromLTWH(x - r * 0.12, base - r * 2.3, r * 0.24, r * 0.6),
            Paint()..color = const Color(0xFF64748B));
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(x, base - r * 1.2),
                width: r * 2.2,
                height: r * 1.4),
            Paint()..color = const Color(0xFF1F2937));
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(x, base - r * 0.5),
                width: r * 2.2,
                height: r * 1.3),
            Paint()..color = const Color(0xFF374151));
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(
                    center: Offset(x, base - r * 0.85),
                    width: r * 2.4,
                    height: r * 0.25),
                Radius.circular(r)),
            Paint()..color = const Color(0xFF9CA3AF));
      }
    } else if (id == 'HO') {
      // Tres hojas de resorte apiladas: largas, un poco curvas, con un ojo en cada punta.
      final hoja = Paint()
        ..color = const Color(0xFF475569)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.045
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final y = arriba + h * 0.02 - i * h * 0.11;
        canvas.drawPath(
            Path()
              ..moveTo(w * 0.1, y)
              ..quadraticBezierTo(w * 0.5, y - h * 0.1, w * 0.9, y),
            hoja);
        for (final x in [0.08, 0.92]) {
          canvas.drawCircle(Offset(w * x, y - h * 0.01), h * 0.035,
              hoja..strokeWidth = h * 0.025);
        }
        hoja.strokeWidth = h * 0.045;
        canvas.drawRect(
            Rect.fromCenter(
                center: Offset(w * 0.5, y - h * 0.05),
                width: w * 0.05,
                height: h * 0.09),
            Paint()..color = const Color(0xFF94A3B8));
      }
    }
  }

  @override
  bool shouldRepaint(_PintorPalet old) => old.id != id;
}
