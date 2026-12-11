// Posición que trae el nombre del repuesto ("AMORTIGUADOR DELANTERO 1721" -> del) y su pareja (posterior).
// Igual que movil/lib/models/posicion.dart.
export const POSICIONES = {
  del: { re: /^DELAN/, texto: 'Delantero', flecha: '⬆', opuesto: 'post' },
  post: { re: /^POST/, texto: 'Posterior', flecha: '⬇', opuesto: 'del' },
  izq: { re: /^IZQ/, texto: 'Izquierdo', flecha: '⬅', opuesto: 'der' },
  der: { re: /^DERECH/, texto: 'Derecho', flecha: '➡', opuesto: 'izq' },
  sup: { re: /^SUPE/, texto: 'Superior', flecha: '⬆', opuesto: 'inf' },
  inf: { re: /^INFE/, texto: 'Inferior', flecha: '⬇', opuesto: 'sup' },
  adm: { re: /^ADMIS/, texto: 'Admisión', flecha: '⤵', opuesto: 'esc' },
  esc: { re: /^ESCAP/, texto: 'Escape', flecha: '⤴', opuesto: 'adm' },
}

// Medida de motor: STD (estándar) o 0.10/0.25/0.50/0.75/1.00 mm (cigüeñal o cilindro rectificado). Igual que en posicion.dart.
export function medida(nombre) {
  const m = nombre.toUpperCase().match(/(?:^|[\s(])(STD|0\.(?:10|25|50|75)|1\.00)(?=[\s)]|$)/)
  return m && (m[1] === 'STD' ? 'STD · Estándar' : `Medida ${m[1]}`)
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
