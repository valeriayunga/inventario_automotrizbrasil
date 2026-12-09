import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import '../models/carrito.dart';
import '../models/filtros.dart';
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
  late final TextEditingController _descController;

  String? _imagenUrlActual;
  XFile? _fotoPendiente;
  bool _guardando = false;
  bool _conDescuento = false;

  @override
  void initState() {
    super.initState();
    _descController =
        TextEditingController(text: widget.producto.descripcion ?? '');
    _imagenUrlActual = widget.producto.imagenUrl;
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

    setState(() {
      _fotoPendiente = archivo;
    });
  }

  Future<void> _guardarCambios() async {
    setState(() => _guardando = true);

    try {
      String? urlFinal = _imagenUrlActual;

      if (_fotoPendiente != null) {
        final bytes = await _fotoPendiente!.readAsBytes();
        urlFinal = await _service.subirImagenProducto(
          codigo: widget.producto.codigo,
          bytes: bytes,
        );
      }

      final actualizado = await _service.actualizarDetalleProducto(
        productoActual: widget.producto,
        nuevaDescripcion: _descController.text,
        nuevaImagenUrl: urlFinal,
      );

      if (!mounted) return;
      Navigator.pop(context, actualizado);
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
        avatarBoxConstraints:
            const BoxConstraints(maxWidth: 48, maxHeight: 18),
        label: Text(texto),
        backgroundColor: color.shade50,
        side: BorderSide(color: color.shade200),
        visualDensity: VisualDensity.compact,
      );

  @override
  Widget build(BuildContext context) {
    final p = widget.producto;

    return Scaffold(
      appBar: AppBar(
        title: Text('Cód: ${p.codigo}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              p.nombre,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            // Las calcula Supabase a partir del nombre (supabase/filtros.sql).
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (deGrupo(p.etiquetas, 'original').isNotEmpty)
                  _etiqueta(Icons.verified, 'Original', Colors.green),
                for (final c in carrosDe(p.etiquetas))
                  _etiqueta(Icons.local_shipping_outlined, c, Colors.blue,
                      logo: logoDe(c)),
                for (final m in deGrupo(p.etiquetas, 'marca'))
                  _etiqueta(Icons.sell_outlined, m, Colors.blueGrey),
              ],
            ),
            const SizedBox(height: 8),
            Text('Stock: ${p.stock}',
                style: TextStyle(color: Colors.blueGrey.shade700)),
            const SizedBox(height: 4),
            Row(
              spacing: 12,
              children: [
                Text(
                  '\$${p.precio1.toStringAsFixed(2)}',
                  style: _conDescuento
                      ? const TextStyle(
                          fontSize: 16,
                          color: Colors.grey,
                          decoration: TextDecoration.lineThrough)
                      : const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold),
                ),
                if (_conDescuento)
                  Text(
                    '\$${p.precio3.toStringAsFixed(2)}',
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange.shade800),
                  ),
              ],
            ),
            // Igual que en la web: solo los repuestos con precio 3 pueden tener descuento.
            if (p.precio3 > 0)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aplicar descuento'),
                value: _conDescuento,
                onChanged: (v) => setState(() => _conDescuento = v),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Agregar al carrito'),
                onPressed: () {
                  carrito.value = cambiar(carrito.value, p, 1,
                      descuento: _conDescuento);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Agregado al carrito')),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 210,
                width: double.infinity,
                color: Colors.blueGrey.shade50,
                child: _fotoPendiente != null
                    ? FutureBuilder(
                        future: _fotoPendiente!.readAsBytes(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }
                          return Image.memory(snapshot.data!,
                              fit: BoxFit.cover);
                        },
                      )
                    : (_imagenUrlActual != null
                        ? Image.network(
                            _imagenUrlActual!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Center(
                              child:
                                  Icon(Icons.broken_image_outlined, size: 48),
                            ),
                          )
                        : const Center(
                            child: Icon(Icons.inventory_2_outlined, size: 48),
                          )),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _guardando
                        ? null
                        : () => _seleccionarFoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Cámara'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _guardando
                        ? null
                        : () => _seleccionarFoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Galería'),
                  ),
                ),
              ],
            ),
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
          ],
        ),
      ),
    );
  }
}
