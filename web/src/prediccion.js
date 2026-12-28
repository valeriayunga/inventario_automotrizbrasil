export const DIA = 86400000

// Desde que hay facturas del SRI, esas son las ventas de verdad: las deducidas del stock
// en esas fechas se quitan para no contar dos veces.
export function ventasReales(ventas) {
  const desde = Math.min(...ventas.filter(v => v.origen === 'factura').map(v => +new Date(v.fecha)))
  return ventas.filter(v => v.origen === 'factura' || +new Date(v.fecha) < desde)
}

export const bajoMinimo = p => p.stock_minimo > 0 && p.stock < p.stock_minimo

// "2026-12" + n meses → "2027-01" (n puede ser negativo).
export const otroMes = (mes, n) => new Date(Date.UTC(+mes.slice(0, 4), +mes.slice(5, 7) - 1 + n, 1)).toISOString().slice(0, 7)

export const CARO = 100 // desde este precio de venta, solo se sugiere tener 1 (poco capital)

// Sugerencia de pedido de un mes: se necesita lo que más se vendió en ese mes o el anterior (o el mínimo);
// pedir = eso menos lo que hay. Los caros, como mucho tener 1.
export function sugerirPedido(productos, ventas, mes) {
  const antes = otroMes(mes, -1), n = {}
  for (const v of ventas) {
    const m = v.fecha.slice(0, 7)
    if (m === mes || m === antes) (n[v.codigo] ??= { antes: 0, ahora: 0 })[m === mes ? 'ahora' : 'antes'] += v.cantidad
  }
  return productos.flatMap(p => {
    const { antes = 0, ahora = 0 } = n[p.codigo] ?? {}
    const hay = Math.max(p.stock, 0), caro = p.precio_1 >= CARO
    const pedir = Math.min(Math.max(ahora, antes, p.stock_minimo ?? 0), caro ? 1 : Infinity) - hay
    return pedir > 0 ? [{ ...p, antes, ahora, pedir, caro }] : []
  })
}
