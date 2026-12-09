import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/carrito.dart';

class CarritoPage extends StatelessWidget {
  const CarritoPage({super.key});

  // Copia el código para pegarlo en el sistema de facturación.
  void _copiar(BuildContext context, String codigo) {
    Clipboard.setData(ClipboardData(text: codigo));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Código $codigo copiado')),
    );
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
                child: Row(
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
              ),
      ),
    );
  }
}
