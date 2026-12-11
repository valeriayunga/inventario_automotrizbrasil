// Descripciones en lista (backend/descripciones.py): "Título" + "• Clave: valor" + "   ◦ detalle".
// Igual que movil/lib/models/descripcion.dart.

// Datos que se pueden sumar al editar, con su ejemplo.
export const CLAVES = {
  'Qué es': 'Ej. retén que sella el eje para que no salga aceite',
  'Dónde va': 'Ej. en la manzana de la rueda trasera',
  'Posición': 'Ej. delantero izquierdo',
  'Para': 'Ej. Mercedes-Benz 1721',
  'Marca': 'Ej. Elring',
  'Número de parte': 'Ej. 033.464',
  'Medidas': 'Una medida por línea. Ej. 85 mm: diámetro interior',
  'Ubicación': 'Ej. Percha A2, al fondo',
  'Dato útil': 'Un consejo para el cliente o el mecánico',
}

// null si es texto escrito a mano (sin "• ").
export function leerDescripcion(texto) {
  const [titulo, ...lineas] = texto.split('\n')
  if (!lineas.some(l => l.startsWith('• '))) return null
  const datos = []
  for (const l of lineas) {
    if (l.startsWith('• ')) {
      const i = l.indexOf(':')
      datos.push(i < 0 ? { clave: l.slice(2).trim(), valor: '', sub: [] }
        : { clave: l.slice(2, i).trim(), valor: l.slice(i + 1).trim(), sub: [] })
    } else if (l.trim().startsWith('◦') && datos.length) datos.at(-1).sub.push(l.trim().slice(1).trim())
  }
  return { titulo: titulo.trim(), datos }
}

// Al revés que leerDescripcion; los datos vacíos no se guardan.
export function armarDescripcion(titulo, datos) {
  let t = titulo.trim()
  for (const d of datos) {
    const sub = d.sub.map(s => s.trim()).filter(Boolean)
    if (!d.valor.trim() && !sub.length) continue
    t += `\n• ${d.clave}:${d.valor.trim() ? ' ' + d.valor.trim() : ''}`
    for (const s of sub) t += `\n   ◦ ${s}`
  }
  return t.trim()
}

// Al editar, cada dato es una caja de texto: en Medidas cada línea es un detalle;
// en los demás, la 1ra línea es el valor y el resto detalles.
export const aCaja = d => [d.valor, ...d.sub].filter(Boolean).join('\n')
export function deCaja(clave, texto) {
  const l = texto.split('\n')
  return clave.startsWith('Medidas') ? { clave, valor: '', sub: l } : { clave, valor: l[0], sub: l.slice(1) }
}
