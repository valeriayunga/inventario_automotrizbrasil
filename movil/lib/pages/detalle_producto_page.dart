import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../models/carrito.dart';
import '../models/filtros.dart';
import '../models/posicion.dart';
import '../models/producto.dart';
import '../services/inventario_service.dart';

class DetalleProductoPage extends StatefulWidget {
  final Producto producto;

  const DetalleProductoPage({super.key, required this.producto});

  @override
  State<DetalleProductoPage> createState() => _DetalleProductoPageState();
}

class _DetalleProductoPageState extends State<DetalleProductoPage> {
  final _service = InventarioService();
  final _picker = ImagePicker();
  late final _descController =
      TextEditingController(text: widget.producto.descripcion ?? '');

  // Se actualiza al guardar; al volver atrás se entrega a la lista.
  late Producto _p = widget.producto;
  // Al editar: fotos ya subidas (String con la URL) o nuevas sin subir (XFile).
  // La primera es la portada (la que sale en la lista y en el catálogo web).
  List<Object> _fotosEdit = [];
  int _pagina = 0; // foto que se está viendo en la ficha
  static const _maxFotos = 5;
  bool _editando = false;
  bool _guardando = false;
  bool _conDescuento = false;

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

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFoto(ImageSource origen) async {
    final archivo = await _picker.pickImage(
      source: origen,
      maxWidth: 1024,
      imageQuality: 75,
    );
    if (archivo == null || !mounted) return;
    setState(() => _fotosEdit.add(archivo));
  }

  // Al tocar ＋: pregunta si la foto sale de la cámara o de la galería.
  Future<void> _agregarFoto() async {
    final origen = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Tomar foto con la cámara'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (origen != null) await _seleccionarFoto(origen);
  }

  void _empezarEdicion() => setState(() {
        _fotosEdit = [..._p.todasLasFotos];
        _editando = true;
      });

  Future<void> _quitarFoto(int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Quitar esta foto?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Quitar')),
        ],
      ),
    );
    if (ok == true) setState(() => _fotosEdit.removeAt(i));
  }

  void _cancelar() => setState(() {
        _editando = false;
        _fotosEdit = [];
        _descController.text = _p.descripcion ?? '';
      });

  Future<void> _guardarCambios() async {
    setState(() => _guardando = true);

    try {
      // Se suben solo las nuevas, en orden; las que ya tenían URL quedan igual.
      // shortcut: las fotos quitadas siguen en Storage (pesan ~60 KB); borrarlas si un día falta espacio.
      final urls = <String>[];
      for (final f in _fotosEdit) {
        urls.add(f is XFile
            ? await _service.subirImagenProducto(
                codigo: _p.codigo, bytes: await f.readAsBytes())
            : f as String);
      }

      final actualizado = await _service.actualizarDetalleProducto(
        productoActual: _p,
        nuevaDescripcion: _descController.text,
        fotos: urls,
      );

      if (!mounted) return;
      setState(() {
        _p = actualizado;
        _fotosEdit = [];
        _pagina = 0;
        _editando = false;
        _guardando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Widget _etiqueta(IconData icono, String texto, MaterialColor color,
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

  // Editor: miniaturas con ✕ para quitar; tocar una la vuelve portada ★.
  Widget _editorFotos() {
    final marca = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text('Fotos (${_fotosEdit.length} de $_maxFotos)',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, f) in _fotosEdit.indexed)
            GestureDetector(
              onTap: _guardando
                  ? null
                  : () => setState(
                      () => _fotosEdit.insert(0, _fotosEdit.removeAt(i))),
              child: Stack(children: [
                Container(
                  width: 96,
                  height: 96,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: i == 0 ? marca : Colors.grey.shade300,
                        width: i == 0 ? 3 : 1),
                  ),
                  child: f is XFile
                      ? FutureBuilder(
                          future: f.readAsBytes(),
                          builder: (_, snap) => snap.hasData
                              ? Image.memory(snap.data!, fit: BoxFit.cover)
                              : const Center(
                                  child: CircularProgressIndicator()))
                      : _imagenRed(f as String),
                ),
                if (i == 0)
                  const Positioned(
                      left: 4,
                      top: 4,
                      child: Icon(Icons.star, color: Colors.amber, size: 22)),
                Positioned(
                  right: 0,
                  top: 0,
                  child: IconButton(
                    visualDensity: VisualDensity.compact,
                    style:
                        IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon:
                        const Icon(Icons.close, color: Colors.white, size: 16),
                    tooltip: 'Quitar foto',
                    onPressed: _guardando ? null : () => _quitarFoto(i),
                  ),
                ),
              ]),
            ),
          if (_fotosEdit.length < _maxFotos)
            Material(
              color: marca.withValues(alpha: 0.08),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: marca, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _guardando ? null : _agregarFoto,
                child: SizedBox(
                  width: 96,
                  height: 96,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 4,
                    children: [
                      Icon(Icons.add_a_photo_outlined, color: marca, size: 30),
                      Text('Agregar',
                          style: TextStyle(
                              color: marca, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ),
        ]),
        if (_fotosEdit.length > 1)
          Text('Toca una foto para hacerla portada ★',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        if (_fotosEdit.length >= _maxFotos)
          Text('Llegaste al máximo de $_maxFotos fotos.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
      ],
    );
  }

  Widget _titulo(String t) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, color: _texto)),
      );

  // Igual que en la web: las descripciones en lista ("Título" + "• Dato: valor" +
  // "   ◦ detalle") se ven como tarjeta; las escritas a mano, como texto normal.
  Widget _descripcion(String texto) {
    final lineas = texto.split('\n');
    if (!lineas.skip(1).any((l) => l.startsWith('• '))) {
      return Text(texto,
          style: const TextStyle(fontSize: 15, height: 1.5, color: _texto));
    }
    final datos = <(String, String, List<String>)>[];
    for (final l in lineas.skip(1)) {
      if (l.startsWith('• ')) {
        final i = l.indexOf(':');
        datos.add(i < 0
            ? (l.substring(2), '', [])
            : (l.substring(2, i), l.substring(i + 1).trim(), []));
      } else if (l.trim().startsWith('◦') && datos.isNotEmpty) {
        datos.last.$3.add(l.trim().substring(1).trim());
      }
    }
    final marca = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: marca.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: marca, width: 5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(lineas.first,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600, color: _texto)),
          ),
          for (final (k, v, sub) in datos)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: k == 'Dato útil' ? Colors.yellow.shade100 : Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(k,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: k == 'Dato útil'
                              ? Colors.amber.shade900
                              : marca)),
                  if (v.isNotEmpty)
                    Text(v, style: const TextStyle(height: 1.4, color: _texto)),
                  for (final s in sub)
                    Text('•  $s',
                        style: const TextStyle(height: 1.4, color: _texto)),
                ],
              ),
            ),
        ],
      ),
    );
  }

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
              onPressed: () {
                _empezarEdicion();
                _agregarFoto();
              },
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(_p.todasLasFotos.isEmpty
                  ? 'Agregar foto'
                  : 'Agregar más fotos'),
            ),
          ),
        const SizedBox(height: 12),
        Text('Cód. ${_p.codigo}',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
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
              _etiqueta(Icons.verified, 'Original', Colors.green),
            for (final c in carrosDe(_p.etiquetas))
              _etiqueta(Icons.local_shipping_outlined, c, Colors.blue,
                  logo: logoDe(c)),
            for (final m in deGrupo(_p.etiquetas, 'marca'))
              _etiqueta(Icons.sell_outlined, m, Colors.blueGrey),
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
              style: const TextStyle(
                  fontSize: 32, fontWeight: FontWeight.w400, color: _texto),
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
                Text(
                    '${posicionesInfo[posiciones(_par!.nombre).first]!.flecha} '
                    'Ver el ${posicionesInfo[posiciones(_par!.nombre).first]!.texto.toLowerCase()} →',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(_par!.nombre,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade700)),
              ],
            ),
          ),
        ],
        _titulo('Descripción'),
        if (_p.descripcion != null)
          _descripcion(_p.descripcion!)
        else
          Text('Sin descripción. Toca el lápiz de arriba para agregar una.',
              style: TextStyle(
                  fontSize: 15, height: 1.5, color: Colors.grey.shade600)),
        const SizedBox(height: 24),
      ];

  List<Widget> _formulario() => [
        _editorFotos(),
        const SizedBox(height: 20),
        TextField(
          controller: _descController,
          minLines: 4,
          maxLines: null,
          decoration: const InputDecoration(
            labelText: 'Descripción / Aplicación / Ubicación',
            hintText: 'Ej. Base motor posterior - Percha A2',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _guardando ? null : _guardarCambios,
            icon: _guardando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_guardando ? 'Guardando...' : 'Guardar cambios'),
          ),
        ),
        TextButton(
          onPressed: _guardando ? null : _cancelar,
          child: const Text('Cancelar'),
        ),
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
          title: Text(_editando ? 'Editar repuesto' : ''),
          actions: [
            if (!_editando)
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Editar descripción y fotos',
                onPressed: _empezarEdicion,
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: _editando ? _formulario() : _ficha(),
        ),
      ),
    );
  }
}
