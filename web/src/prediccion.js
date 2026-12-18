export const DIA = 86400000

// Qué pedir: con lo vendido en los últimos 90 días, para cuántos días alcanza el stock.
// Devuelve los que alcanzan para menos de 30 días, primero los más urgentes.
export function quePedir(productos, ventas, hoy = Date.now()) {
  const n = {}
  for (const v of ventas) if (hoy - new Date(v.fecha) <= 90 * DIA) n[v.codigo] = (n[v.codigo] ?? 0) + v.cantidad
  return productos.filter(p => n[p.codigo])
    .map(p => ({ ...p, porMes: n[p.codigo] / 3, alcanza: Math.max(p.stock, 0) / (n[p.codigo] / 90) }))
    .filter(p => p.alcanza < 30).sort((a, b) => a.alcanza - b.alcanza)
}
