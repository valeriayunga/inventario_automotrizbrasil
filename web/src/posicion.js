// Posición que trae el nombre del repuesto ("AMORTIGUADOR DELANTERO 1721" -> del) y su pareja (posterior).
// Igual que movil/lib/models/posicion.dart.
// icono: dibujo de Material Icons (los mismos de la app del celular).
export const POSICIONES = {
  del: { re: /^DELAN/, texto: 'Delantero', icono: 'M4 12l1.41 1.41L11 7.83V20h2V7.83l5.58 5.59L20 12l-8-8-8 8z', opuesto: 'post' },
  post: { re: /^POST/, texto: 'Posterior', icono: 'M20 12l-1.41-1.41L13 16.17V4h-2v12.17l-5.58-5.59L4 12l8 8 8-8z', opuesto: 'del' },
  izq: { re: /^IZQ/, texto: 'Izquierdo', icono: 'M20 11H7.83l5.59-5.59L12 4l-8 8 8 8 1.41-1.41L7.83 13H20v-2z', opuesto: 'der' },
  der: { re: /^DERECH/, texto: 'Derecho', icono: 'M12 4l-1.41 1.41L16.17 11H4v2h12.17l-5.58 5.59L12 20l8-8z', opuesto: 'izq' },
  sup: { re: /^SUPE/, texto: 'Superior', icono: 'M8 11h3v10h2V11h3l-4-4-4 4zM4 3v2h16V3H4z', opuesto: 'inf' },
  inf: { re: /^INFE/, texto: 'Inferior', icono: 'M16 13h-3V3h-2v10H8l4 4 4-4zM4 19v2h16v-2H4z', opuesto: 'sup' },
  adm: { re: /^ADMIS/, texto: 'Admisión', icono: 'M14.5 17c0 1.65-1.35 3-3 3s-3-1.35-3-3h2c0 .55.45 1 1 1s1-.45 1-1-.45-1-1-1H2v-2h9.5c1.65 0 3 1.35 3 3zM19 6.5C19 4.57 17.43 3 15.5 3S12 4.57 12 6.5h2c0-.83.67-1.5 1.5-1.5s1.5.67 1.5 1.5S16.33 8 15.5 8H2v2h13.5c1.93 0 3.5-1.57 3.5-3.5zm-.5 4.5H2v2h16.5c.83 0 1.5.67 1.5 1.5s-.67 1.5-1.5 1.5v2c1.93 0 3.5-1.57 3.5-3.5S20.43 11 18.5 11z', opuesto: 'esc' },
  esc: { re: /^ESCAP/, texto: 'Escape', icono: 'M12 6c2.62 0 4.88 1.86 5.39 4.43l.3 1.5 1.53.11c1.56.1 2.78 1.41 2.78 2.96 0 1.65-1.35 3-3 3H6c-2.21 0-4-1.79-4-4 0-2.05 1.53-3.76 3.56-3.97l1.07-.11.5-.95C8.08 7.14 9.94 6 12 6m0-2C9.11 4 6.6 5.64 5.35 8.04 2.34 8.36 0 10.91 0 14c0 3.31 2.69 6 6 6h13c2.76 0 5-2.24 5-5 0-2.64-2.05-4.78-4.65-4.96C18.67 6.59 15.64 4 12 4z', opuesto: 'adm' },
}

// Medida de motor: STD (estándar) o 0.10/0.25/0.50/0.75/1.00 mm (cigüeñal o cilindro rectificado). Igual que en posicion.dart.
export function medida(nombre) {
  const n = nombre.toUpperCase()
  const mm = n.match(/(?:^|[\s(])(\d+(?:\.\d+)?)\s?MM(?=[\s)]|$)/)
  const rect = n.match(/(?:^|[\s(])(STD|0\.(?:10|25|50|75)|1\.(?:00|50))(?=[\s)]|$)/)
  const m = [mm && mm[1] + ' mm', rect && rect[1]].filter(Boolean)
  return m.length ? m.join(' · ') : null
}

const palabras = nombre => nombre.toUpperCase().split(/[\s/.,*-]+/).filter(Boolean)
const posDe = palabra => Object.keys(POSICIONES).find(k => POSICIONES[k].re.test(palabra))

export const posiciones = nombre => [...new Set(palabras(nombre).map(posDe).filter(Boolean))]

// Parte el nombre en lo de antes y después de la posición; solo si tiene una sola posición y no empieza con ella.
function partir(nombre) {
  const ps = posiciones(nombre)
  const w = palabras(nombre)
  const i = w.findIndex(x => posDe(x) === ps[0])
  return ps.length === 1 && i > 0 ? { pos: ps[0], antes: w.slice(0, i), despues: w.slice(i + 1) } : null
}

// Texto para buscar candidatos a pareja: lo que va antes de la posición ("AMORTIGUADOR").
// Solo eso, porque el buscador exige todas las palabras y la pareja tiene otro número de parte.
export function busquedaPar(nombre) {
  const n = partir(nombre)
  return n && n.antes.join(' ')
}

// Carros del repuesto; "Mercedes (todos)" sobra si ya hay un modelo ("Mercedes 1721"). Igual que carrosDe.
function carros(p) {
  const c = (p.etiquetas ?? []).filter(e => e.startsWith('carro:')).map(e => e.replace(' (todos)', ''))
  return c.filter(x => !c.some(o => o.startsWith(x + ' ')))
}

// Pareja: mismo comienzo ("AMORTIGUADOR"), posición contraria y el mismo carro; gana la de más palabras en común.
export function elegirPar(p, candidatos) {
  const n = partir(p.nombre)
  if (!n) return null
  const resto = new Set(n.despues)
  const susCarros = carros(p)
  let mejor = null, max = -1
  for (const c of candidatos) {
    const o = partir(c.nombre)
    if (!o || o.pos !== POSICIONES[n.pos].opuesto || o.antes.join(' ') !== n.antes.join(' ')) continue
    if (!carros(c).some(x => susCarros.includes(x))) continue
    const comunes = o.despues.filter(x => resto.has(x)).length
    if (comunes > max) [mejor, max] = [c, comunes]
  }
  return mejor
}
