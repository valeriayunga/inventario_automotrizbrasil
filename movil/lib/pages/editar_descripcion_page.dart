import 'package:material_ui/material_ui.dart';
import '../models/descripcion.dart';
import '../models/producto.dart';
import '../services/inventario_service.dart';

// Datos que se pueden sumar, con su ejemplo. Los mismos que usa backend/descripciones.py.
const _claves = {
  'Qué es': 'Ej. retén que sella el eje para que no salga aceite',
  'Dónde va': 'Ej. en la manzana de la rueda trasera',
  'Posición': 'Ej. delantero izquierdo',
  'Para': 'Ej. Mercedes-Benz 1721',
  'Marca': 'Ej. Elring',
  'Número de parte': 'Ej. 033.464',
  'Medidas': 'Una medida por línea. Ej. 85 mm: diámetro interior',
  'Ubicación': 'Ej. Percha A2, al fondo',
  'Dato útil': 'Un consejo para el cliente o el mecánico',
};

class _Campo {
  final String clave;
  final TextEditingController texto;
  _Campo(this.clave, String valor) : texto = TextEditingController(text: valor);
  // Medidas: cada línea es un detalle (◦). Los demás: 1ra línea el valor, el resto detalles.
  bool get soloDetalles => clave.startsWith('Medidas');
  Dato get dato {
    final l = texto.text.split('\n');
    return soloDetalles
        ? (clave: clave, valor: '', sub: l)
        : (clave: clave, valor: l.first, sub: l.skip(1).toList());
  }
}

// Pantalla solo para la descripción, por partes (título y datos) en vez de un texto largo.
class EditarDescripcionPage extends StatefulWidget {
  final Producto producto;
  const EditarDescripcionPage({super.key, required this.producto});

  @override
  State<EditarDescripcionPage> createState() => _EditarDescripcionPageState();
}

class _EditarDescripcionPageState extends State<EditarDescripcionPage> {
  final _service = InventarioService();
  late final TextEditingController _titulo;
  final _campos = <_Campo>[];
  TextEditingController? _libre; // descripción escrita a mano (sin "• ")
  bool _vistaPrevia = false;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    final texto = widget.producto.descripcion ?? '';
    final d = leerDescripcion(texto);
    if (d != null) {
      _titulo = TextEditingController(text: d.titulo);
      for (final x in d.datos) {
        _campos.add(_Campo(
            x.clave, [if (x.valor.isNotEmpty) x.valor, ...x.sub].join('\n')));
      }
    } else if (texto.isNotEmpty) {
      _titulo = TextEditingController();
      _libre = TextEditingController(text: texto);
    } else {
      // Sin descripción: se empieza con los datos más comunes, vacíos.
      _titulo = TextEditingController();
      for (final k in ['Qué es', 'Para', 'Ubicación']) {
        _campos.add(_Campo(k, ''));
      }
    }
  }

  @override
  void dispose() {
    _titulo.dispose();
    _libre?.dispose();
    for (final c in _campos) {
      c.texto.dispose();
    }
    super.dispose();
  }

  String get _texto {
    if (_libre != null) return _libre!.text.trim();
    final datos = _campos.map((c) => c.dato).toList();
    final titulo =
        _titulo.text.trim().isEmpty && armarDescripcion('', datos).isNotEmpty
            ? widget.producto.nombre
            : _titulo.text;
    return armarDescripcion(titulo, datos);
  }

  Future<void> _agregarDato() async {
    final usadas = _campos.map((c) => c.clave.split(' (').first).toSet();
    final clave = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('¿Qué dato quieres agregar?',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          for (final k in _claves.keys.where((k) => !usadas.contains(k)))
            ListTile(
              leading: const Icon(Icons.add),
              title: Text(k),
              subtitle: Text(_claves[k]!),
              onTap: () => Navigator.pop(c, k),
            ),
        ]),
      ),
    );
    if (clave != null) setState(() => _campos.add(_Campo(clave, '')));
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    try {
      final actualizado = await _service.actualizarDetalleProducto(
        productoActual: widget.producto,
        nuevaDescripcion: _texto,
        fotos: widget.producto.todasLasFotos,
      );
      if (mounted) Navigator.pop(context, actualizado);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  InputDecoration _caja(String pista) => InputDecoration(
        hintText: pista,
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.grey.shade300)),
      );

  Widget _tarjetaCampo(int i, Color marca) {
    final c = _campos[i];
    final util = c.clave == 'Dato útil';
    final color = util ? Colors.amber.shade900 : marca;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
      decoration: BoxDecoration(
        color: util ? Colors.yellow.shade100 : marca.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(c.clave,
                style: TextStyle(fontWeight: FontWeight.w600, color: color)),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            tooltip: 'Quitar ${c.clave}',
            onPressed: () =>
                setState(() => _campos.removeAt(i).texto.dispose()),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextField(
            controller: c.texto,
            minLines: c.soloDetalles ? 3 : 1,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: _caja(_claves[c.clave.split(' (').first] ?? ''),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final marca = Theme.of(context).colorScheme.primary;
    final texto = _texto;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Descripción'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _vistaPrevia = !_vistaPrevia),
            icon: Icon(
                _vistaPrevia ? Icons.edit_outlined : Icons.visibility_outlined),
            label: Text(_vistaPrevia ? 'Editar' : 'Ver cómo queda'),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.producto.nombre,
            style: TextStyle(color: Colors.grey.shade700)),
        const SizedBox(height: 12),
        if (_vistaPrevia)
          texto.isEmpty
              ? Text('La descripción está vacía.',
                  style: TextStyle(color: Colors.grey.shade600))
              : tarjetaDescripcion(context, texto)
        else if (_libre != null)
          TextField(
            controller: _libre,
            minLines: 6,
            maxLines: null,
            textCapitalization: TextCapitalization.sentences,
            decoration: _caja('Descripción, aplicación, ubicación…'),
          )
        else ...[
          TextField(
            controller: _titulo,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: _caja('Título. Ej. Retén de rueda delantera')
                .copyWith(labelText: 'Título'),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < _campos.length; i++) _tarjetaCampo(i, marca),
          OutlinedButton.icon(
            onPressed: _agregarDato,
            icon: const Icon(Icons.add),
            label: const Text('Agregar dato'),
          ),
        ],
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
            label: Text(_guardando ? 'Guardando...' : 'Guardar descripción'),
          ),
        ),
      ),
    );
  }
}
