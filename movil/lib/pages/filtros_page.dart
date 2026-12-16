import 'package:material_ui/material_ui.dart';
import '../models/filtros.dart';

const gruposFiltro = {'carro': 'Carro', 'sistema': 'Sistema', 'tipo': 'Tipo'};

// Pantalla de filtros estilo "Categorías" de Mercado Libre: grupos a la izquierda,
// opciones en círculos a la derecha. Al tocar una opción vuelve con los filtros elegidos.
class FiltrosPage extends StatefulWidget {
  final Map<String, List<String>> filtros;
  final Map<String, String> elegidos; // grupo -> opción, ej. {'carro': 'Scania'}
  const FiltrosPage({super.key, required this.filtros, required this.elegidos});

  @override
  State<FiltrosPage> createState() => _FiltrosPageState();
}

class _FiltrosPageState extends State<FiltrosPage> {
  String _grupo = 'carro';

  void _elegir(String? opcion) {
    final r = {...widget.elegidos}..remove(_grupo);
    if (opcion != null) r[_grupo] = opcion;
    Navigator.pop(context, r);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final actual = widget.elegidos[_grupo];
    final opciones = widget.filtros[_grupo] ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('Filtros'), actions: [
        if (widget.elegidos.isNotEmpty)
          TextButton(
              onPressed: () => Navigator.pop(context, <String, String>{}),
              child: const Text('Quitar todos')),
      ]),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 110,
            color: Colors.grey.shade100,
            child: ListView(children: [
              for (final g in gruposFiltro.entries)
                InkWell(
                  onTap: () => setState(() => _grupo = g.key),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 22, 8, 22),
                    decoration: BoxDecoration(
                      color: g.key == _grupo ? Colors.white : null,
                      border: Border(
                        left: BorderSide(
                            width: 3,
                            color: g.key == _grupo ? color : Colors.transparent),
                        bottom: BorderSide(color: Colors.grey.shade300),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.value,
                            style: TextStyle(
                                fontSize: 15,
                                color: g.key == _grupo ? color : null,
                                fontWeight: g.key == _grupo
                                    ? FontWeight.w600
                                    : null)),
                        if (widget.elegidos[g.key] != null)
                          Text(widget.elegidos[g.key]!,
                              style: TextStyle(fontSize: 11, color: color)),
                      ],
                    ),
                  ),
                ),
            ]),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(8),
              childAspectRatio: 0.72,
              children: [
                _opcion('Todos', null, actual == null, color),
                for (final o in opciones) _opcion(o, o, o == actual, color),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _opcion(String texto, String? valor, bool marcado, Color color) {
    final icono = Icon(valor == null ? Icons.apps : Icons.build_circle_outlined,
        color: Colors.blueGrey.shade400, size: 30);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _elegir(valor),
      child: Column(
        children: [
          const SizedBox(height: 8),
          Container(
            width: 64,
            height: 64,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.grey.shade100,
              border: Border.all(
                  width: 2, color: marcado ? color : Colors.transparent),
            ),
            // Solo los carros tienen logo; si no carga, queda el ícono.
            child: _grupo == 'carro' && valor != null
                ? Image.network(logoDe(valor),
                    errorBuilder: (_, __, ___) => icono)
                : icono,
          ),
          const SizedBox(height: 6),
          Text(texto,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 13,
                  color: marcado ? color : null,
                  fontWeight: marcado ? FontWeight.w600 : null)),
        ],
      ),
    );
  }
}
