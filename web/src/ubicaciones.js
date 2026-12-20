// Lugares del local para la página Ubicación, vistos desde arriba (la entrada abajo), según el dibujo del local.
// x, y, w, h: posición en el mapa (100 de ancho x 106 de alto). niveles: 0 = sin niveles (pared, piso, escalera).
// lados: estantes grandes con repuestos por el frente y por atrás; el texto dice cuál es el frente.
// Los estantes van numerados del 1 al 13 (el número se ve en el mapa).
// Para mover o sumar un lugar, cambia esta lista. No cambies el id de un lugar ya usado: así está guardado en los repuestos.
const medio = [1, 2, 3, 4, 5, 6].map(n => ({ id: `M${n}`, corto: `${n}`, nombre: `Estante ${n} (del medio)`, niveles: 6, lados: 'mirando a la entrada', x: 39, y: 82 - (n - 1) * 8.8, w: 26, h: 5 }))

export const LUGARES = [
  ...medio,
  { id: 'PA', corto: 'Piso 3', nombre: 'Piso 3 (detrás del estante 6)', niveles: 0, x: 44, y: 30, w: 16, h: 5 },
  { id: 'PL', corto: 'Piso 1', nombre: 'Piso 1 (a la izquierda del medio)', niveles: 0, x: 29, y: 52, w: 8, h: 6.5 },
  { id: 'PR', corto: 'Piso 2', nombre: 'Piso 2 (a la derecha del medio)', niveles: 0, x: 67.5, y: 50, w: 12, h: 8 },
  { id: 'I1', corto: '8', nombre: 'Estante 8 (izquierdo de atrás)', niveles: 6, lados: 'mirando a los estantes del medio', x: 17, y: 33, w: 7, h: 20 },
  { id: 'I2', corto: '7', nombre: 'Estante 7 (izquierdo de adelante)', niveles: 6, lados: 'mirando a los estantes del medio', x: 17, y: 60, w: 7, h: 17 },
  { id: 'ES', corto: 'Escalera', nombre: 'Escalera (turquetas, boyas)', niveles: 0, x: 10, y: 83, w: 13, h: 21 },
  { id: 'VI', corto: 'Vitrina 1', nombre: 'Vitrina 1 (izquierda)', niveles: 0, x: 2, y: 63, w: 11, h: 14 },
  { id: 'CO', corto: 'Colgantes', nombre: 'Pared de colgantes', niveles: 0, x: 2, y: 45, w: 5.5, h: 13 },
  { id: 'PU', corto: 'Pulmones', nombre: 'Pulmones (en el palet, bajo los colgantes)', niveles: 0, palet: true, x: 8, y: 45, w: 5.5, h: 13 },
  { id: 'MA', corto: '9 Madera', nombre: 'Estante 9 (de madera)', niveles: 4, x: 5, y: 19, w: 8, h: 19 },
  { id: 'PI', corto: 'Piso 4', nombre: 'Piso 4 (fondo izquierda)', niveles: 0, x: 2, y: 2, w: 10, h: 14 },
  { id: 'F1', corto: '12', nombre: 'Estante 12 (pequeño del fondo)', niveles: 6, x: 68, y: 12.5, w: 20, h: 6 },
  { id: 'HO', corto: 'Hojas', nombre: 'Hojas (en los palets)', niveles: 0, palet: true, x: 84, y: 20, w: 13, h: 23 },
  { id: 'VD', corto: 'Vitrina 2', nombre: 'Vitrina 2 (derecha)', niveles: 0, x: 76, y: 66, w: 22, h: 10 },
  { id: 'D1', corto: '13', nombre: 'Estante 13 (derecho, junto a la entrada)', niveles: 6, x: 75, y: 79.5, w: 23, h: 4.5 },
  { id: 'B1', corto: '10', nombre: 'Estante 10 (cuarto del fondo)', niveles: 6, x: 62, y: 3.5, w: 34, h: 2.5 },
  { id: 'B2', corto: '11', nombre: 'Estante 11 (cuarto del fondo)', niveles: 6, x: 62, y: 7.5, w: 34, h: 2.5 },
]

// "M3-4-A" -> { lugar: Estante 3, nivel: 4, lado: 'A' }. Nivel 1 = el de abajo. Lo que no se reconoce da lugar null.
export function separar(u) {
  const [id, n, lado] = (u ?? '').split('-')
  return { lugar: LUGARES.find(l => l.id === id) ?? null, nivel: n ? Number(n) : null, lado: lado ?? null }
}

export const LADOS = { F: 'Frente', A: 'Atrás' }

export function textoUbicacion(u) {
  const { lugar, nivel, lado } = separar(u)
  if (!lugar) return u || null
  return [lugar.nombre, nivel && `Nivel ${nivel}`, LADOS[lado]].filter(Boolean).join(' · ')
}

export const juntar = (id, nivel, lado) => [id, nivel, nivel && lado].filter(Boolean).join('-')
