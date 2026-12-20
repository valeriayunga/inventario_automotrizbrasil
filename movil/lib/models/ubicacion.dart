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
Widget lineaUbicacion(String? u, {double tamano = 13}) {
  final t = textoUbicacion(u);
  if (t == null) return const SizedBox.shrink();
  return Row(children: [
    Icon(Icons.place, size: tamano + 3, color: Colors.deepPurple),
    const SizedBox(width: 4),
    Flexible(
      child: Text(t,
          style: TextStyle(
              fontSize: tamano,
              fontWeight: FontWeight.w600,
              color: Colors.deepPurple)),
    ),
  ]);
}
