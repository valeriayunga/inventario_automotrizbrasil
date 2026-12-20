import 'package:material_ui/material_ui.dart';

// Nombres de los lugares del local. Igual que web/src/ubicaciones.js (allá está el mapa y se guardan).
const _lugares = {
  'M1': 'Estante 1 (del medio)',
  'M2': 'Estante 2 (del medio)',
  'M3': 'Estante 3 (del medio)',
  'M4': 'Estante 4 (del medio)',
  'M5': 'Estante 5 (del medio)',
  'M6': 'Estante 6 (del medio)',
  'I2': 'Estante 7 (izquierdo de adelante)',
  'I1': 'Estante 8 (izquierdo de atrás)',
  'MA': 'Estante 9 (de madera)',
  'B1': 'Estante 10 (cuarto del fondo)',
  'B2': 'Estante 11 (cuarto del fondo)',
  'F1': 'Estante 12 (pequeño del fondo)',
  'D1': 'Estante 13 (derecho, junto a la entrada)',
  'PL': 'Piso 1 (a la izquierda del medio)',
  'PR': 'Piso 2 (a la derecha del medio)',
  'PA': 'Piso 3 (detrás del estante 6)',
  'PI': 'Piso 4 (fondo izquierda)',
  'VI': 'Vitrina 1 (izquierda)',
  'VD': 'Vitrina 2 (derecha)',
  'CO': 'Pared de colgantes',
  'PU': 'Pulmones (en el palet, bajo los colgantes)',
  'ES': 'Escalera (turquetas, boyas)',
  'HO': 'Hojas (en los palets)',
};
const _lados = {'F': 'Frente', 'A': 'Atrás'};

// "M3-4-A" -> "Estante 3 (del medio) · Nivel 4 · Atrás". Sin ubicación da null.
String? textoUbicacion(String? u) {
  if (u == null || u.isEmpty) return null;
  final p = u.split('-');
  final lugar = _lugares[p[0]];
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
Widget recuadroUbicacion(String u) => Container(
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
      ]),
    );
