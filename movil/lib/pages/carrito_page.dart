import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/carrito.dart';
import '../services/inventario_service.dart';

class CarritoPage extends StatelessWidget {
  const CarritoPage({super.key});

  // Copia el código para pegarlo en el sistema de facturación.
  void _copiar(BuildContext context, String codigo) {
    Clipboard.setData(ClipboardData(text: codigo));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Código $codigo copiado')),
    );
  }

  // Pide el cliente (de la lista del sistema, por nombre o cédula) y guarda el carrito
  // como cotización o como fiado (Por cobrar).
  Future<void> _guardar(
      BuildContext context, List<ItemCarrito> items, bool fiado) async {
    final service = InventarioService();
    final List<Map<String, dynamic>> lista;
    try {
      lista = await service.clientes();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se pudo cargar los clientes: $e')));
      }
      return;
    }
    if (!context.mounted) return;
    var texto = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(fiado ? 'Fiar a…' : 'Guardar cotización'),
        content: Autocomplete<Map<String, dynamic>>(
          optionsBuilder: (v) {
            final t = v.text.toLowerCase().trim();
            if (t.length < 2) return const [];
            return lista
                .where((c) =>
                    (c['nombre'] as String).toLowerCase().contains(t) ||
                    (c['apodo'] ?? '').toString().toLowerCase().contains(t) ||
                    (c['ruc'] ?? '').toString().contains(t))
                .take(30);
          },
          displayStringForOption: (c) => c['nombre'],
          onSelected: (c) => texto = c['nombre'],
          optionsViewBuilder: (_, elegir, opciones) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxHeight: 260, maxWidth: 280),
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
                        subtitle: Text([c['ruc'], c['ciudad']]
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
            autofocus: true,
            decoration: const InputDecoration(
                labelText: 'Cliente', hintText: 'Nombre o cédula'),
            onChanged: (t) => texto = t,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(fiado ? 'Fiar' : 'Guardar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final aviso = ScaffoldMessenger.of(context);
    final c = elegirCliente(lista, texto);
    if (c == null) {
      aviso.showSnackBar(const SnackBar(
          content:
              Text('Elige un cliente de la lista (por nombre o cédula).')));
      return;
    }
    final cliente = c['nombre'] as String;
    try {
      if (fiado) {
        await service.fiar(aFiados(cliente, items));
        carrito.value = []; // ya quedó anotado: así no se fía dos veces
      } else {
        await service.guardarCotizacion(aCotizacion(cliente, items));
      }
      aviso.showSnackBar(SnackBar(
          content: Text(fiado
              ? 'Fiado a ${cliente.trim()} anotado en Por cobrar ✓'
              : 'Cotización de ${cliente.trim()} guardada ✓')));
    } catch (e) {
      aviso.showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: carrito,
      builder: (context, items, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Carrito'),
          actions: [
            if (items.isNotEmpty)
              TextButton(
                onPressed: () => carrito.value = [],
                child: const Text('Vaciar'),
              ),
          ],
        ),
        body: items.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Agrega repuestos con el botón del carrito en la lista o desde la ficha.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final i = items[index];
                  final p = i.producto;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.copy, size: 16),
                            label: Text(p.codigo),
                            tooltip: 'Copiar código',
                            onPressed: () => _copiar(context, p.codigo),
                          ),
                          Text(p.nombre,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          if (tieneDescuento(p))
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              title: const Text('Aplicar descuento'),
                              value: i.descuento,
                              onChanged: (_) => carrito.value =
                                  alternarDescuento(carrito.value, p.codigo),
                            ),
                          Row(
                            children: [
                              Text('\$${precio(i).toStringAsFixed(2)} c/u'),
                              const Spacer(),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                tooltip: 'Quitar uno',
                                onPressed: () => carrito.value =
                                    cambiar(carrito.value, p, -1),
                              ),
                              Text('${i.cant}',
                                  style: const TextStyle(fontSize: 16)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                tooltip: 'Sumar uno',
                                onPressed: () => carrito.value =
                                    cambiar(carrito.value, p, 1),
                              ),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  '\$${(precio(i) * i.cant).toStringAsFixed(2)}',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        bottomNavigationBar: items.isEmpty
            ? null
            : Container(
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    Row(
                      children: [
                        const Text('Total', style: TextStyle(fontSize: 18)),
                        const Spacer(),
                        Text(
                          '\$${total(items).toStringAsFixed(2)}',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    Row(spacing: 8, children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _guardar(context, items, false),
                          icon: const Icon(Icons.receipt_long),
                          label: const Text('Cotizar'),
                        ),
                      ),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => _guardar(context, items, true),
                          icon: const Icon(Icons.account_balance_wallet),
                          label: const Text('Fiar'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
      ),
    );
  }
}
