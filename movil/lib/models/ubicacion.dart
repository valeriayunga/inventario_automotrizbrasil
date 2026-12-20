import 'package:material_ui/material_ui.dart';

// Lugares del local, igual que web/src/ubicaciones.js (mismos ids, nombres y posición en el mapa).
// x, y, w, h: posición en el mapa (100 de ancho x 106 de alto, la entrada abajo). niveles: 0 = sin niveles.
// lados: estantes con repuestos por el frente y por atrás; el texto dice cuál es el frente.
// No cambies el id de un lugar ya usado: así está guardado en los repuestos.
class Lugar {
  final String id, corto, nombre;
  final int niveles;
  final String? lados;
  final bool palet;
  final double x, y, w, h;
  const Lugar(this.id, this.corto, this.nombre, this.niveles, this.x, this.y,
      this.w, this.h,
      {this.lados, this.palet = false});
}

final lugares = [
  for (var n = 1; n <= 6; n++)
    Lugar(
        'M$n', '$n', 'Estante $n (del medio)', 6, 39, 82 - (n - 1) * 8.8, 26, 5,
        lados: 'mirando a la entrada'),
  Lugar('PA', 'Piso 3', 'Piso 3 (detrás del estante 6)', 0, 44, 30, 16, 5),
  Lugar('PL', 'Piso 1', 'Piso 1 (a la izquierda del medio)', 0, 29, 52, 8, 6.5),
  Lugar('PR', 'Piso 2', 'Piso 2 (a la derecha del medio)', 0, 67.5, 50, 12, 8),
  Lugar('I1', '8', 'Estante 8 (izquierdo de atrás)', 6, 17, 33, 7, 20,
      lados: 'mirando a los estantes del medio'),
  Lugar('I2', '7', 'Estante 7 (izquierdo de adelante)', 6, 17, 60, 7, 17,
      lados: 'mirando a los estantes del medio'),
  Lugar('ES', 'Escalera', 'Escalera (turquetas, boyas)', 0, 10, 83, 13, 21),
  Lugar('VI', 'Vitrina 1', 'Vitrina 1 (izquierda)', 0, 2, 63, 11, 14),
  Lugar('CO', 'Colgantes', 'Pared de colgantes', 0, 2, 45, 5.5, 13),
  Lugar('PU', 'Pulmones', 'Pulmones (en el palet, bajo los colgantes)', 0, 8,
      45, 5.5, 13,
      palet: true),
  Lugar('MA', '9 Madera', 'Estante 9 (de madera)', 4, 5, 19, 8, 19),
  Lugar('PI', 'Piso 4', 'Piso 4 (fondo izquierda)', 0, 2, 2, 10, 14),
  Lugar('F1', '12', 'Estante 12 (pequeño del fondo)', 6, 68, 12.5, 20, 6),
  Lugar('HO', 'Hojas', 'Hojas (en los palets)', 0, 84, 20, 13, 23, palet: true),
  Lugar('VD', 'Vitrina 2', 'Vitrina 2 (derecha)', 0, 76, 66, 22, 10),
  Lugar('D1', '13', 'Estante 13 (derecho, junto a la entrada)', 6, 75, 79.5, 23,
      4.5),
  Lugar('B1', '10', 'Estante 10 (cuarto del fondo)', 6, 62, 3.5, 34, 2.5),
  Lugar('B2', '11', 'Estante 11 (cuarto del fondo)', 6, 62, 7.5, 34, 2.5),
];

Lugar? lugarDe(String id) {
  for (final l in lugares) {
    if (l.id == id) return l;
  }
  return null;
}

// "M3-4-A" -> (Estante 3, 4, 'A'). Nivel 1 = el de abajo.
(Lugar?, int?, String?) separar(String? u) {
  final p = (u ?? '').split('-');
  return (
    lugarDe(p[0]),
    p.length > 1 ? int.tryParse(p[1]) : null,
    p.length > 2 ? p[2] : null
  );
}

String juntar(String id, int? nivel, String? lado) => [
      id,
      if (nivel != null) '$nivel',
      if (nivel != null && lado != null) lado
    ].join('-');

const _lados = {'F': 'Frente', 'A': 'Atrás'};

// "M3-4-A" -> "Estante 3 (del medio) · Nivel 4 · Atrás". Sin ubicación da null.
String? textoUbicacion(String? u) {
  if (u == null || u.isEmpty) return null;
  final p = u.split('-');
  final lugar = lugarDe(p[0])?.nombre;
  if (lugar == null) return u;
  return [
    lugar,
    if (p.length > 1) 'Nivel ${p[1]}',
    if (p.length > 2) _lados[p[2]] ?? p[2],
  ].join(' · ');
}

// 📍 y el texto de la ubicación; nada si el repuesto todavía no tiene.
Widget lineaUbicacion(String? u) {
  final t = textoUbicacion(u);
  if (t == null) return const SizedBox.shrink();
  return Row(children: [
    const Icon(Icons.place, size: 16, color: Colors.deepPurple),
    const SizedBox(width: 4),
    Flexible(
      child: Text(t,
          style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple)),
    ),
  ]);
}

// En la ficha va en un recuadro ámbar para que resalte. Igual que la web (.ficha-ubicacion).
// alTocar: el recuadro se vuelve botón "Ver en el mapa" (en la ficha).
Widget recuadroUbicacion(String u, {VoidCallback? alTocar}) => Material(
    color: Colors.transparent,
    child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            border: Border.all(color: const Color(0xFFF59E0B), width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(children: [
            const Icon(Icons.place, color: Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(textoUbicacion(u) ?? u,
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF78350F))),
            ),
            if (alTocar != null) ...[
              const Text('Ver en el mapa',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: Color(0xFFB45309))),
              const Icon(Icons.chevron_right, color: Color(0xFFB45309)),
            ],
          ]),
        )));
