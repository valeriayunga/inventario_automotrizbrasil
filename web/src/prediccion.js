export const DIA = 86400000

// Desde que hay facturas del SRI, esas son las ventas de verdad: las deducidas del stock
// en esas fechas se quitan para no contar dos veces.
export function ventasReales(ventas) {
  const desde = Math.min(...ventas.filter(v => v.origen === 'factura').map(v => +new Date(v.fecha)))
  return ventas.filter(v => v.origen === 'factura' || +new Date(v.fecha) < desde)
}

export const bajoMinimo = p => p.stock_minimo > 0 && p.stock < p.stock_minimo

// Qué pedir: los que están bajo su stock mínimo, y (con ventas) los que se acaban en menos de 30 días
// según lo vendido en los últimos 90. conVentas = false mientras no haya ventas suficientes.
export function quePedir(productos, ventas, { hoy = Date.now(), conVentas = true } = {}) {
  const n = {}
  if (conVentas) for (const v of ventas) if (hoy - new Date(v.fecha) <= 90 * DIA) n[v.codigo] = (n[v.codigo] ?? 0) + v.cantidad
  return productos
    .map(p => ({ ...p, porMes: n[p.codigo] ? n[p.codigo] / 3 : null, alcanza: n[p.codigo] ? Math.max(p.stock, 0) / (n[p.codigo] / 90) : null }))
    .filter(p => bajoMinimo(p) || (p.alcanza != null && p.alcanza < 30))
    // Primero lo más urgente: los días que alcanza, o qué tan lejos está del mínimo (0 = no hay).
    .sort((a, b) => urgencia(a) - urgencia(b))
}

const urgencia = p => Math.min(p.alcanza ?? Infinity, bajoMinimo(p) ? (Math.max(p.stock, 0) / p.stock_minimo) * 30 : Infinity)
