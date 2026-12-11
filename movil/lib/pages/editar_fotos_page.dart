import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../models/producto.dart';
import '../services/inventario_service.dart';

// Pantalla solo para las fotos: agregar (cámara o galería), quitar y elegir portada.
// Al guardar devuelve el producto actualizado.
class EditarFotosPage extends StatefulWidget {
  final Producto producto;
  final bool abrirAgregar; // abre el menú de cámara/galería apenas entra
  const EditarFotosPage(
      {super.key, required this.producto, this.abrirAgregar = false});

  @override
  State<EditarFotosPage> createState() => _EditarFotosPageState();
}

class _EditarFotosPageState extends State<EditarFotosPage> {
  static const _maxFotos = 5;
  final _service = InventarioService();
  final _picker = ImagePicker();
  // Fotos ya subidas (String con la URL) o nuevas sin subir (XFile). La primera es la portada.
  late final List<Object> _fotos = [...widget.producto.todasLasFotos];
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (widget.abrirAgregar) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _agregarFoto());
    }
  }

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
    if (origen == null) return;
    final archivo = await _picker.pickImage(
        source: origen, maxWidth: 1024, imageQuality: 75);
    if (archivo != null && mounted) setState(() => _fotos.add(archivo));
  }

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
    if (ok == true) setState(() => _fotos.removeAt(i));
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    try {
      // Se suben solo las nuevas, en orden; las que ya tenían URL quedan igual.
      // shortcut: las fotos quitadas siguen en Storage (pesan ~60 KB); borrarlas si un día falta espacio.
      final urls = <String>[];
      for (final f in _fotos) {
        urls.add(f is XFile
            ? await _service.subirImagenProducto(
                codigo: widget.producto.codigo, bytes: await f.readAsBytes())
            : f as String);
      }
      final actualizado = await _service.actualizarDetalleProducto(
        productoActual: widget.producto,
        nuevaDescripcion: widget.producto.descripcion,
        fotos: urls,
      );
      if (mounted) Navigator.pop(context, actualizado);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  Widget _miniatura(int i, Object f, Color marca) => GestureDetector(
        onTap: _guardando
            ? null
            : () => setState(() => _fotos.insert(0, _fotos.removeAt(i))),
        child: Stack(children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: i == 0 ? marca : Colors.grey.shade300,
                  width: i == 0 ? 3 : 1),
            ),
            child: SizedBox.expand(
              child: f is XFile
                  ? FutureBuilder(
                      future: f.readAsBytes(),
                      builder: (_, snap) => snap.hasData
                          ? Image.memory(snap.data!, fit: BoxFit.cover)
                          : const Center(child: CircularProgressIndicator()))
                  : Image.network(f as String,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.broken_image_outlined)),
            ),
          ),
          if (i == 0)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: marca, borderRadius: BorderRadius.circular(20)),
                child: const Text('★ Portada',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          Positioned(
            right: 2,
            top: 2,
            child: IconButton(
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(backgroundColor: Colors.black54),
              icon: const Icon(Icons.close, color: Colors.white, size: 16),
              tooltip: 'Quitar foto',
              onPressed: _guardando ? null : () => _quitarFoto(i),
            ),
          ),
        ]),
      );

  Widget _botonAgregar(Color marca) => Material(
        color: marca.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: marca, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _guardando ? null : _agregarFoto,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              Icon(Icons.add_a_photo_outlined, color: marca, size: 32),
              Text('Agregar',
                  style: TextStyle(color: marca, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final marca = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('Fotos del repuesto')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.producto.nombre,
            style: TextStyle(color: Colors.grey.shade700)),
        const SizedBox(height: 4),
        Text('${_fotos.length} de $_maxFotos fotos',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final (i, f) in _fotos.indexed) _miniatura(i, f, marca),
            if (_fotos.length < _maxFotos) _botonAgregar(marca),
          ],
        ),
        const SizedBox(height: 12),
        Text(
            _fotos.length >= _maxFotos
                ? 'Llegaste al máximo de $_maxFotos fotos.'
                : _fotos.length > 1
                    ? 'Toca una foto para hacerla portada ★ (la que sale en la lista).'
                    : 'La primera foto es la portada: la que sale en la lista.',
            style: TextStyle(color: Colors.grey.shade700)),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            style:
                FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: _guardando ? null : _guardar,
            icon: _guardando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: Text(_guardando ? 'Guardando...' : 'Guardar fotos'),
          ),
        ),
      ),
    );
  }
}
