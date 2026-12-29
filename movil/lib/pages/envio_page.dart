import 'package:material_ui/material_ui.dart';
import '../models/carrito.dart';
import '../services/inventario_service.dart';

// Etiqueta de envío: se elige el cliente (nombre, cédula o el teléfono copiado del WhatsApp)
// y se manda a la compu de la tienda; el programa de allá (impresora/etiquetas.py) la imprime en la Epson.
// Desde Clientes llega con el cliente ya elegido.
class EnvioPage extends StatefulWidget {
  final Map<String, dynamic>? cliente;

  const EnvioPage({super.key, this.cliente});

  @override
  State<EnvioPage> createState() => _EnvioPageState();
}

class _EnvioPageState extends State<EnvioPage> {
  final _service = InventarioService();
  late final _lista = _service.clientes();
  final _destino = TextEditingController();
  Map<String, dynamic>? _cliente;
  bool _enviando = false;
  bool _chica = false; // Pequeña: para paquetes chicos, igual que en la web

  @override
  void initState() {
    super.initState();
    if (widget.cliente != null) _elegir(widget.cliente!);
  }

  @override
  void dispose() {
    _destino.dispose();
    super.dispose();
  }

  void _elegir(Map<String, dynamic> c) => setState(() {
        _cliente = c;
        _destino.text = [c['direccion'], c['ciudad']]
            .whereType<String>()
            .where((t) => t.trim().isNotEmpty)
            .join(', ');
      });

  Future<void> _mandar() async {
    final c = _cliente!;
    setState(() => _enviando = true);
    try {
      await _service.mandarImprimir(c['nombre'], c['ruc'], _destino.text.trim(),
          chica: _chica, proveedor: c['proveedor'] == true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Listo: la etiqueta ya está en la compu para imprimir')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('No se pudo mandar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _cliente;
    final ruc = c?['ruc'] as String?;
    // Cédula sin el 001 del RUC, igual que la etiqueta de la web.
    final cedula = ruc != null && RegExp(r'^\d{10}001$').hasMatch(ruc)
        ? ruc.substring(0, 10)
        : ruc;
    return Scaffold(
      appBar: AppBar(title: const Text('Etiqueta de envío')),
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
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Autocomplete<Map<String, dynamic>>(
                optionsBuilder: (v) => buscarClientes(s.data!, v.text),
                displayStringForOption: (c) => c['nombre'],
                onSelected: _elegir,
                optionsViewBuilder: (_, elegir, opciones) => Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxHeight: 300, maxWidth: 360),
                      child: ListView(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        children: [
                          for (final c in opciones)
                            ListTile(
                              dense: true,
                              title: Text(c['apodo'] == null
                                  ? c['nombre']
                                  : '${c['apodo']} · ${c['nombre']}'),
                              subtitle: Text([c['telefono'], c['ciudad']]
                                  .whereType<String>()
                                  .join(' · ')),
                              onTap: () => elegir(c),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                fieldViewBuilder: (_, controller, foco, __) => TextField(
                  controller: controller,
                  focusNode: foco,
                  decoration: const InputDecoration(
                    labelText: 'Cliente',
                    hintText: 'Nombre, cédula o teléfono del WhatsApp',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              if (c != null) ...[
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('PARA',
                            style: TextStyle(fontSize: 12, color: Colors.grey)),
                        Text(c['nombre'],
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.bold)),
                        if (cedula != null)
                          Text(c['proveedor'] == true
                              ? 'RUC $ruc'
                              : 'C.I. $cedula'),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _destino,
                          decoration: const InputDecoration(
                            labelText: 'Destino',
                            hintText: 'Ciudad, dirección o agencia',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: SegmentedButton(
                            segments: const [
                              ButtonSegment(
                                  value: false,
                                  icon: Icon(Icons.inventory_2),
                                  label: Text('Grande')),
                              ButtonSegment(
                                  value: true,
                                  icon: Icon(Icons.inventory_2_outlined),
                                  label: Text('Pequeña')),
                            ],
                            selected: {_chica},
                            onSelectionChanged: (s) =>
                                setState(() => _chica = s.first),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _enviando ? null : _mandar,
                            icon: const Icon(Icons.print),
                            label: Text(
                                _enviando ? 'Mandando…' : 'Mandar a imprimir'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
