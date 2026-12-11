import 'package:material_ui/material_ui.dart';

// Descripciones en lista (las de backend/descripciones.py y la web):
// "Título" + "• Clave: valor" + "   ◦ detalle" (las medidas van como detalles).
typedef Dato = ({String clave, String valor, List<String> sub});

// null si es texto escrito a mano (sin "• ").
({String titulo, List<Dato> datos})? leerDescripcion(String texto) {
  final lineas = texto.split('\n');
  if (!lineas.skip(1).any((l) => l.startsWith('• '))) return null;
  final datos = <Dato>[];
  for (final l in lineas.skip(1)) {
    if (l.startsWith('• ')) {
      final i = l.indexOf(':');
      datos.add(i < 0
          ? (clave: l.substring(2).trim(), valor: '', sub: <String>[])
          : (
              clave: l.substring(2, i).trim(),
              valor: l.substring(i + 1).trim(),
              sub: <String>[]
            ));
    } else if (l.trim().startsWith('◦') && datos.isNotEmpty) {
      datos.last.sub.add(l.trim().substring(1).trim());
    }
  }
  return (titulo: lineas.first.trim(), datos: datos);
}

// Al revés que leerDescripcion; los datos vacíos no se guardan.
String armarDescripcion(String titulo, List<Dato> datos) {
  final b = StringBuffer(titulo.trim());
  for (final d in datos) {
    final sub = d.sub.map((s) => s.trim()).where((s) => s.isNotEmpty);
    if (d.valor.trim().isEmpty && sub.isEmpty) continue;
    b.write(
        '\n• ${d.clave}:${d.valor.trim().isEmpty ? '' : ' ${d.valor.trim()}'}');
    for (final s in sub) {
      b.write('\n   ◦ $s');
    }
  }
  return b.toString().trim();
}

const _texto = Color(0xDD000000);

// Tarjeta de la ficha (igual que la web); el texto escrito a mano se ve normal.
Widget tarjetaDescripcion(BuildContext context, String texto) {
  final d = leerDescripcion(texto);
  if (d == null) {
    return Text(texto,
        style: const TextStyle(fontSize: 15, height: 1.5, color: _texto));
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
          child: Text(d.titulo,
              style: const TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w600, color: _texto)),
        ),
        for (final (:clave, :valor, :sub) in d.datos)
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color:
                  clave == 'Dato útil' ? Colors.yellow.shade100 : Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(clave,
                    style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: clave == 'Dato útil'
                            ? Colors.amber.shade900
                            : marca)),
                if (valor.isNotEmpty)
                  Text(valor,
                      style: const TextStyle(height: 1.4, color: _texto)),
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
