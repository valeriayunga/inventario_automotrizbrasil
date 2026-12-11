import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/carrito.dart';
import '../services/inventario_service.dart';
import 'cotizaciones_page.dart';

class CarritoPage extends StatelessWidget {
  const CarritoPage({super.key});

  // Copia el código para pegarlo en el sistema de facturación.
  void _copiar(BuildContext context, String codigo) {
    Clipboard.setData(ClipboardData(text: codigo));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Código $codigo copiado')),
    );
  }

  // Pide el cliente (sugiere los que ya existen) y guarda el carrito como cotización.
  Future<void> _guardarCotizacion(
      BuildContext context, List<ItemCarrito> items) async {
    final service = InventarioService();
    final nombres = await service.clientes().catchError((_) => <String>[]);
    if (!context.mounted) return;
    var cliente = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Guardar cotización'),
        content: Autocomplete<String>(
          optionsBuilder: (v) => nombres.where(
              (n) => n.toLowerCase().contains(v.text.toLowerCase().trim())),
          onSelected: (n) => cliente = n,
          fieldViewBuilder: (_, controller, foco, __) => TextField(
            controller: controller,
            focusNode: foco,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: 'Cliente', hintText: 'Taller Don Luis'),
            onChanged: (t) => cliente = t,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final aviso = ScaffoldMessenger.of(context);
    if (cliente.trim().isEmpty) {
      aviso.showSnackBar(
          const SnackBar(content: Text('Escribe el nombre del cliente.')));
      return;
    }
    try {
      await service.guardarCotizacion(aCotizacion(cliente, items));
      aviso.showSnackBar(SnackBar(
          content: Text('Cotización de ${cliente.trim()} guardada ✓')));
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
            IconButton(
              icon: const Icon(Icons.receipt_long_outlined),
              tooltip: 'Ver cotizaciones',
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const CotizacionesPage())),
            ),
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
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _guardarCotizacion(context, items),
                        icon: const Icon(Icons.receipt_long),
                        label: const Text('Guardar cotización'),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
