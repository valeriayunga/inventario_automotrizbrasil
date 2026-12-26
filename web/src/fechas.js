// Fechas para elegir semana (lunes a domingo) o mes en el Dashboard y en Efectivo.
export const isoDia = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
export const fechaBonita = f => new Date(f + 'T12:00').toLocaleDateString('es', { weekday: 'short', day: 'numeric', month: 'long' })

export function diasDel(modo, d) {
  const desde = modo === 'semana'
    ? new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7) // lunes
    : new Date(d.getFullYear(), d.getMonth(), 1)
  const n = modo === 'semana' ? 7 : new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
  return Array.from({ length: n }, (_, i) => new Date(desde.getFullYear(), desde.getMonth(), desde.getDate() + i))
}
