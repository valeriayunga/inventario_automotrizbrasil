import 'dart:ui' as ui;

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../models/carrito.dart';
import '../models/descripcion.dart';
import '../models/filtros.dart';
import '../models/nombre_corto.dart';
import '../models/posicion.dart';
import '../models/producto.dart';
import '../models/ubicacion.dart';
import '../services/inventario_service.dart';
import 'editar_descripcion_page.dart';
import 'editar_fotos_page.dart';
import 'ubicacion_page.dart' show verEnMapa;

class DetalleProductoPage extends StatefulWidget {
  final Producto producto;

  const DetalleProductoPage({super.key, required this.producto});

  @override
  State<DetalleProductoPage> createState() => _DetalleProductoPageState();
}

class _DetalleProductoPageState extends State<DetalleProductoPage> {
  final _service = InventarioService();

  // Se actualiza al guardar; al volver atrás se entrega a la lista.
  late Producto _p = widget.producto;
  int _pagina = 0; // foto que se está viendo en la ficha
  static const _maxFotos = 5;
  bool _conDescuento = false;
  bool _verUbicacion =
      false; // la ubicación sale escondida; se despliega al tocarla

  static const _texto = Color(0xDD000000); // casi negro, como en las tiendas

  // Pareja del repuesto (el posterior del delantero...), igual que en la web.
  Producto? _par;

  @override
  void initState() {
    super.initState();
    _buscarPar();
  }

  Future<void> _buscarPar() async {
    final q = busquedaPar(_p.nombre);
    if (q == null) return;
    try {
      final candidatos = await _service.buscarProductos(q);
      if (mounted) setState(() => _par = elegirPar(_p, candidatos));
    } catch (_) {
      // Sin internet no se muestra el botón; la ficha sigue funcionando.
    }
  }

  // Manda la foto que se está viendo y el nombre corto; en el menú del celular se elige WhatsApp.
  Future<void> _compartir() async {
    final fotos = _p.todasLasFotos;
    try {
      final files = <XFile>[];
      if (fotos.isNotEmpty) {
        final res = await http
            .get(Uri.parse(fotos[_pagina.clamp(0, fotos.length - 1)]));
        if (res.statusCode != 200) throw Exception('foto ${res.statusCode}');
        // WhatsApp toma las fotos .webp como sticker: se mandan como PNG.
        final cuadro = await (await ui.instantiateImageCodec(res.bodyBytes))
            .getNextFrame();
        final png =
            await cuadro.image.toByteData(format: ui.ImageByteFormat.png);
        files.add(
            XFile.fromData(png!.buffer.asUint8List(), mimeType: 'image/png'));
      }
      await SharePlus.instance.share(ShareParams(
          text: nombreCorto(_p.nombre,
              _p.etiquetas), // como en la etiqueta, sin códigos del proveedor
          files: files,
          fileNameOverrides: files.isEmpty ? null : ['${_p.codigo}.png']));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se pudo enviar la foto: $e')));
      }
    }
  }

  // Etiqueta térmica del producto: se elige la plantilla y se manda a la compu de la
  // impresora (el programa Etiquetas.exe de la tienda la imprime solo).
  Future<void> _etiqueta() async {
    final nombre =
        TextEditingController(text: nombreCorto(_p.nombre, _p.etiquetas));
    var tipo = 'pequena';
    var copias = 1;
    String? estado; // null | 'mandando' | 'listo' | mensaje de error
    // El diálogo no se cierra al mandar: así se revisa lo editado y se mandan más copias.
    await showDialog<void>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> mandar() async {
            set(() => estado = 'mandando');
            final texto = nombre.text.trim();
            try {
              await _service.mandarEtiqueta(
                  _p.codigo, texto.isEmpty ? _p.nombre : texto, tipo, copias);
              if (!d.mounted) return; // cerraron el diálogo mientras mandaba
              set(() => estado = 'listo');
              await Future.delayed(const Duration(milliseconds: 2500));
              if (d.mounted && estado == 'listo') set(() => estado = null);
            } catch (e) {
              if (d.mounted) set(() => estado = 'No se pudo mandar: $e');
            }
          }

          return AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            title: const Text('Imprimir etiqueta'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                            value: 'pequena', label: Text('Caja pequeña')),
                        ButtonSegment(
                            value: 'grande', label: Text('Caja grande')),
                      ],
                      selected: {tipo},
                      showSelectedIcon: false,
                      onSelectionChanged: (v) => set(() => tipo = v.first),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nombre,
                      minLines: 3,
                      maxLines: null,
                      style: const TextStyle(fontSize: 18),
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                          labelText: 'Nombre en la etiqueta',
                          helperText: 'Puedes acortarlo',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      const Text('Copias'),
                      const Spacer(),
                      IconButton(
                          onPressed:
                              copias > 1 ? () => set(() => copias--) : null,
                          icon: const Icon(Icons.remove)),
                      Text('$copias', style: const TextStyle(fontSize: 18)),
                      IconButton(
                          onPressed:
                              copias < 50 ? () => set(() => copias++) : null,
                          icon: const Icon(Icons.add)),
                    ]),
                    if (estado != null &&
                        estado != 'mandando' &&
                        estado != 'listo')
                      Text(estado!,
                          style:
                              TextStyle(color: Theme.of(d).colorScheme.error)),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(d),
                  child: const Text('Cerrar')),
              FilledButton.icon(
                  onPressed: estado == 'mandando' ? null : mandar,
                  icon: Icon(estado == 'listo' ? Icons.check : Icons.print),
                  label: Text(estado == 'listo'
                      ? 'Mandada'
                      : estado == 'mandando'
                          ? 'Mandando…'
                          : 'Mandar a imprimir')),
            ],
          );
        },
      ),
    );
    // Sin dispose: el diálogo todavía usa el campo mientras se cierra.
  }

  // Abre la pantalla de fotos o de descripción; si se guardó, la ficha se actualiza.
  Future<void> _editar(Widget pantalla) async {
    final editado = await Navigator.push<Producto>(
        context, MaterialPageRoute(builder: (_) => pantalla));
    if (editado != null && mounted) {
      setState(() {
        _p = editado;
        _pagina = 0;
      });
    }
  }

  Widget _imagenRed(String url) => Image.network(
        url,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) =>
            const Center(child: Icon(Icons.broken_image_outlined, size: 48)),
      );

  // Fotos de la ficha: se deslizan con el dedo; los puntitos dicen cuántas hay.
  Widget _foto() {
    final fotos = _p.todasLasFotos;
    if (fotos.isEmpty) {
      return AspectRatio(
          aspectRatio: 4 / 3,
          child: Center(
              child: Icon(Icons.inventory_2_outlined,
                  size: 64, color: Colors.grey.shade400)));
    }
    return Column(children: [
      AspectRatio(
        aspectRatio: 4 / 3,
        child: PageView(
          onPageChanged: (i) => setState(() => _pagina = i),
          children: [for (final url in fotos) _imagenRed(url)],
        ),
      ),
      if (fotos.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              for (var i = 0; i < fotos.length; i++)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _pagina
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade300,
                  ),
                ),
            ],
          ),
        ),
    ]);
  }

  Widget _titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, color: _texto)),
      );

  Widget _stock() {
    final (icono, texto, color) = _p.stock <= 0
        ? (Icons.cancel_outlined, 'Agotado', Colors.red.shade700)
        : _p.stock <= 3
            ? (
                Icons.warning_amber,
                '¡Últimas ${_p.stock} unidades!',
                Colors.orange.shade800
              )
            : (
                Icons.check_circle_outline,
                'Disponible · ${_p.stock} unidades',
                Colors.green.shade700
              );
    return Row(spacing: 6, children: [
      Icon(icono, size: 20, color: color),
      Text(texto, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    ]);
  }

  List<Widget> _ficha() => [
        _foto(),
        if (_p.todasLasFotos.length < _maxFotos)
          Align(
            child: TextButton.icon(
              onPressed: () =>
                  _editar(EditarFotosPage(producto: _p, abrirAgregar: true)),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(_p.todasLasFotos.isEmpty
                  ? 'Agregar foto'
                  : 'Agregar más fotos'),
            ),
          ),
        const SizedBox(height: 12),
        Text(
            'Cód. ${_p.codigo}${_p.cbarras == null ? '' : '  ·  Barras ${_p.cbarras}'}',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
        if (_p.ubicacion != null) ...[
          const SizedBox(height: 6),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topLeft,
            child: _verUbicacion
                ? recuadroUbicacion(_p.ubicacion!, alTocar: () {
                    verEnMapa.value =
                        null; // así avisa aunque sea el mismo repuesto
                    verEnMapa.value = _p;
                    Navigator.popUntil(context, (r) => r.isFirst);
                  })
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFB45309),
                      side:
                          const BorderSide(color: Color(0xFFF59E0B), width: 2),
                      textStyle: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    icon: const Icon(Icons.place),
                    label: const Text('Ver ubicación  ▾'),
                    onPressed: () => setState(() => _verUbicacion = true),
                  ),
          ),
        ],
        const SizedBox(height: 6),
        chipsPosicion(_p.nombre),
        const SizedBox(height: 4),
        Text(_p.nombre,
            style: const TextStyle(
                fontSize: 20, fontWeight: FontWeight.w600, color: _texto)),
        const SizedBox(height: 8),
        // Las calcula Supabase a partir del nombre (supabase/filtros.sql).
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (deGrupo(_p.etiquetas, 'original').isNotEmpty)
              etiqueta(Icons.verified, 'Original', Colors.green),
            for (final c in carrosDe(_p.etiquetas))
              etiqueta(Icons.local_shipping_outlined, c, Colors.blue,
                  logo: logoDe(c)),
            for (final m in deGrupo(_p.etiquetas, 'marca'))
              etiqueta(Icons.sell_outlined, m, Colors.blueGrey,
                  logo: logoMarca(m)),
          ],
        ),
        const SizedBox(height: 16),
        if (_conDescuento)
          Text('\$${_p.precio1.toStringAsFixed(2)}',
              style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade600,
                  decoration: TextDecoration.lineThrough)),
        Row(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '\$${(_conDescuento ? _p.precio3 : _p.precio1).toStringAsFixed(2)}',
              // Azul oscuro y en negrita para leerlo fácil. Igual que la web.
              style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E40AF)),
            ),
            if (_conDescuento)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Ahorras \$${(_p.precio1 - _p.precio3).toStringAsFixed(2)}',
                  style: TextStyle(
                      color: Colors.green.shade700,
                      fontWeight: FontWeight.w600),
                ),
              ),
          ],
        ),
        if (_p.precioCalculado)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(8)),
            child: const Text(
                '⚠ Precio calculado: no tiene precio en el sistema, se sacó del costo + IVA 15% ÷ 0.85',
                style: TextStyle(
                    color: Color(0xFF92400E), fontWeight: FontWeight.w600)),
          ),
        // Igual que en la web: solo los repuestos con precio 3 pueden tener descuento.
        if (tieneDescuento(_p))
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Aplicar descuento'),
            value: _conDescuento,
            onChanged: (v) => setState(() => _conDescuento = v),
          ),
        const SizedBox(height: 8),
        _stock(),
        const SizedBox(height: 16),
        // Primero la etiqueta: es lo que más se usa. Igual que la web.
        SizedBox(
          width: double.infinity,
          height: 56,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                textStyle:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            icon: const Icon(Icons.print, size: 26),
            label: const Text('Imprimir etiqueta'),
            onPressed: _etiqueta,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Agregar al carrito'),
            onPressed: () {
              carrito.value =
                  cambiar(carrito.value, _p, 1, descuento: _conDescuento);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Agregado al carrito')),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF128C7E),
                side: const BorderSide(color: Color(0xFF128C7E))),
            icon: const Icon(Icons.share),
            label: const Text('Enviar foto y nombre por WhatsApp'),
            onPressed: _compartir,
          ),
        ),
        if (_par != null) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.all(12),
                alignment: Alignment.centerLeft),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => DetalleProductoPage(producto: _par!))),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(posicionesInfo[posiciones(_par!.nombre).first]!.icono,
                      size: 18),
                  const SizedBox(width: 4),
                  Text(
                      'Ver el ${posicionesInfo[posiciones(_par!.nombre).first]!.texto.toLowerCase()} →',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ]),
                Text(_par!.nombre,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade700)),
              ],
            ),
          ),
        ],
        Row(children: [
          Expanded(child: _titulo('Descripción')),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextButton.icon(
              onPressed: () => _editar(EditarDescripcionPage(producto: _p)),
              icon: const Icon(Icons.edit_note),
              label: Text(_p.descripcion == null ? 'Escribir' : 'Editar'),
            ),
          ),
        ]),
        if (_p.descripcion != null)
          tarjetaDescripcion(context, _p.descripcion!)
        else
          Text('Sin descripción todavía.',
              style: TextStyle(
                  fontSize: 15, height: 1.5, color: Colors.grey.shade600)),
        const SizedBox(height: 24),
      ];

  @override
  Widget build(BuildContext context) {
    // Al volver atrás (botón o gesto) se entrega el producto con lo guardado.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _p);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          actions: [
            PopupMenuButton<Widget>(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onSelected: _editar,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: EditarFotosPage(producto: _p),
                  child: const ListTile(
                      leading: Icon(Icons.photo_library_outlined),
                      title: Text('Editar fotos')),
                ),
                PopupMenuItem(
                  value: EditarDescripcionPage(producto: _p),
                  child: const ListTile(
                      leading: Icon(Icons.edit_note),
                      title: Text('Editar descripción')),
                ),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: _ficha(),
        ),
      ),
    );
  }
}

// Etiqueta con logo (carro o marca del repuesto); la usan la ficha y las tarjetas del catálogo.
Widget etiqueta(IconData icono, String texto, MaterialColor color,
        {String? logo}) =>
    Chip(
      avatar: logo == null
          ? Icon(icono, size: 18, color: color.shade700)
          // Si el logo no carga, queda el ícono.
          : Image.network(logo,
              height: 18,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  Icon(icono, size: 18, color: color.shade700)),
      avatarBoxConstraints: const BoxConstraints(maxWidth: 48, maxHeight: 18),
      label: Text(texto),
      backgroundColor: color.shade50,
      side: BorderSide(color: color.shade200),
      visualDensity: VisualDensity.compact,
    );

// Etiquetas de carro y marca con logo, para la tarjeta del catálogo.
Widget logosProducto(List<String> etiquetas) => Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final c in carrosDe(etiquetas))
          etiqueta(Icons.local_shipping_outlined, c, Colors.blue,
              logo: logoDe(c)),
        for (final m in deGrupo(etiquetas, 'marca'))
          etiqueta(Icons.sell_outlined, m, Colors.blueGrey, logo: logoMarca(m)),
      ],
    );
