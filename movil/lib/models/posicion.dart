import 'package:material_ui/material_ui.dart';
import 'producto.dart';

// Posición que trae el nombre del repuesto ("AMORTIGUADOR DELANTERO 1721" -> del) y su pareja (posterior).
// Igual que web/src/posicion.js.
const posicionesInfo = {
  'del': (re: r'^DELAN', texto: 'Delantero', flecha: '⬆', opuesto: 'post'),
  'post': (re: r'^POST', texto: 'Posterior', flecha: '⬇', opuesto: 'del'),
  'izq': (re: r'^IZQ', texto: 'Izquierdo', flecha: '⬅', opuesto: 'der'),
  'der': (re: r'^DERECH', texto: 'Derecho', flecha: '➡', opuesto: 'izq'),
  'sup': (re: r'^SUPE', texto: 'Superior', flecha: '⬆', opuesto: 'inf'),
  'inf': (re: r'^INFE', texto: 'Inferior', flecha: '⬇', opuesto: 'sup'),
  'adm': (re: r'^ADMIS', texto: 'Admisión', flecha: '⤵', opuesto: 'esc'),
  'esc': (re: r'^ESCAP', texto: 'Escape', flecha: '⤴', opuesto: 'adm'),
};

List<String> _palabras(String nombre) => nombre
    .toUpperCase()
    .split(RegExp(r'[\s/.,*-]+'))
    .where((w) => w.isNotEmpty)
    .toList();

String? _posDe(String palabra) {
  for (final e in posicionesInfo.entries) {
    if (RegExp(e.value.re).hasMatch(palabra)) return e.key;
  }
  return null;
}

List<String> posiciones(String nombre) =>
    _palabras(nombre).map(_posDe).nonNulls.toSet().toList();

// Lo de antes y después de la posición; solo si tiene una sola posición y no empieza con ella.
({String pos, List<String> antes, List<String> despues})? _partir(
    String nombre) {
  final ps = posiciones(nombre);
  final w = _palabras(nombre);
  if (ps.length != 1) return null;
  final i = w.indexWhere((x) => _posDe(x) == ps.first);
  if (i <= 0) return null;
  return (pos: ps.first, antes: w.sublist(0, i), despues: w.sublist(i + 1));
}

// Texto para buscar candidatos: lo que va antes de la posición ("AMORTIGUADOR").
String? busquedaPar(String nombre) => _partir(nombre)?.antes.join(' ');

// Carros del repuesto; "Mercedes (todos)" sobra si ya hay un modelo. Igual que carrosDe.
List<String> _carros(Producto p) {
  final c = [
    for (final e in p.etiquetas)
      if (e.startsWith('carro:')) e.replaceAll(' (todos)', ''),
  ];
  return [
    for (final x in c)
      if (!c.any((o) => o.startsWith('$x '))) x
  ];
}

// Pareja: mismo comienzo, posición contraria y el mismo carro; gana la de más palabras en común.
Producto? elegirPar(Producto p, List<Producto> candidatos) {
  final n = _partir(p.nombre);
  if (n == null) return null;
  final susCarros = _carros(p);
  Producto? mejor;
  var max = -1;
  for (final c in candidatos) {
    final o = _partir(c.nombre);
    if (o == null ||
        o.pos != posicionesInfo[n.pos]!.opuesto ||
        o.antes.join(' ') != n.antes.join(' ') ||
        !_carros(c).any(susCarros.contains)) {
      continue;
    }
    final comunes = o.despues.where(n.despues.contains).length;
    if (comunes > max) (mejor, max) = (c, comunes);
  }
  return mejor;
}

// Etiquetas "⬆ Delantero" / "⬇ Posterior"...: verde azulado una, naranja su pareja (igual que la web).
// Medida de motor: STD (estándar) o 0.10/0.25/0.50/0.75/1.00 mm. Igual que medida() en posicion.js.
String? medida(String nombre) {
  final m = RegExp(r'(?:^|[\s(])(STD|0\.(?:10|25|50|75)|1\.00)(?=[\s)]|$)')
      .firstMatch(nombre.toUpperCase());
  if (m == null) return null;
  return m[1] == 'STD' ? 'STD · Estándar' : 'Medida ${m[1]}';
}

const _verdes = ['del', 'izq', 'sup', 'adm'];

Widget chipsPosicion(String nombre) {
  final ps = posiciones(nombre);
  final med = medida(nombre);
  if (ps.isEmpty && med == null) return const SizedBox.shrink();
  return Wrap(spacing: 4, runSpacing: 4, children: [
    for (final k in ps)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _verdes.contains(k)
              ? const Color(0xFFCCFBF1)
              : const Color(0xFFFFEDD5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('${posicionesInfo[k]!.flecha} ${posicionesInfo[k]!.texto}',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: _verdes.contains(k)
                    ? const Color(0xFF115E59)
                    : const Color(0xFF9A3412))),
      ),
    if (med != null)
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFEDE9FE),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('📏 $med',
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Color(0xFF5B21B6))),
      ),
  ]);
}
