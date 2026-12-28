// Marcas de carro de cada repuesto, sacadas de sus etiquetas "carro:..." (supabase/filtros.sql).
// "Mercedes (todos)", "VW (todos)" y "Scania (todos)" cuentan como la marca; los modelos (Mercedes 1721, Scania K380...) no se repiten.
export function marcas(p) {
  const m = (p.etiquetas ?? [])
    .filter(e => e.startsWith('carro:'))
    .map(e => e.slice(6))
    .filter(e => !/^(Mercedes|VW|Scania) (?!\(todos\))/.test(e))
    .map(e => e.replace(' (todos)', ''))
  return m.length ? m : ['Sin marca']
}

// Sistemas (Motor, Frenos y aire...) de cada repuesto, de sus etiquetas "sistema:...".
export const sistemas = p => {
  const s = (p.etiquetas ?? []).filter(e => e.startsWith('sistema:')).map(e => e.slice(8))
  return s.length ? s : ['Sin sistema']
}

// Cuenta cuántos repuestos hay en cada grupo, de mayor a menor: [[nombre, cantidad], ...].
export function contar(productos, grupos) {
  const n = {}
  for (const p of productos) for (const g of grupos(p)) n[g] = (n[g] ?? 0) + 1
  return Object.entries(n).sort((a, b) => b[1] - a[1])
}

// Marcas de las gráficas y del pedido, en orden fijo. Lo demás va a "Otras / sin marca".
export const MARCAS_VENTA = ['Mercedes', 'Scania', 'VW', 'Hino', 'Otras / sin marca']
export const OTRAS = MARCAS_VENTA.length - 1
// índices de MARCAS_VENTA de un repuesto
export const marcaIndices = p => [...new Set(marcas(p).map(m => { const i = MARCAS_VENTA.indexOf(m); return i < 0 ? OTRAS : i }))]
