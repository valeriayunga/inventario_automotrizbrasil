export const dinero = n => '$' + Number(n).toFixed(2)

// Suma o resta unidades; con 0 unidades el producto sale del carrito.
// descuento solo cuenta cuando el producto entra nuevo (desde la ficha con el descuento activado).
export function cambiar(carrito, p, delta, descuento = false) {
  if (!carrito.some(i => i.codigo === p.codigo)) {
    if (delta <= 0) return carrito
    const { codigo, nombre, precio_1, precio_3 } = p
    return [...carrito, { codigo, nombre, precio_1, precio_3, cant: delta, descuento }]
  }
  return carrito
    .map(i => i.codigo === p.codigo ? { ...i, cant: i.cant + delta } : i)
    .filter(i => i.cant > 0)
}

// Prende o apaga el descuento de un solo producto.
export const alternarDescuento = (carrito, codigo) =>
  carrito.map(i => i.codigo === codigo ? { ...i, descuento: !i.descuento } : i)

export const tieneDescuento = i => i.precio_3 > 0

// Con descuento se usa precio_3; si el producto no tiene (0), se queda el precio normal.
export const precio = i => i.descuento && tieneDescuento(i) ? i.precio_3 : i.precio_1

export const total = carrito => carrito.reduce((s, i) => s + precio(i) * i.cant, 0)

// Fila para la tabla cotizaciones (supabase/cotizaciones.sql): guarda el precio que se usó, con o sin descuento.
export const aCotizacion = (cliente, carrito) => ({
  cliente: cliente.trim(),
  items: carrito.map(i => ({ codigo: i.codigo, nombre: i.nombre, cant: i.cant, precio: precio(i) })),
  total: Math.round(total(carrito) * 100) / 100,
})

// Nombres de clientes ya usados en cotizaciones y fiados, para no escribir el mismo de dos formas.
export async function clientes(supabase) {
  const [c, f] = await Promise.all([supabase.from('cotizaciones').select('cliente'), supabase.from('fiados').select('cliente')])
  return [...new Set([...(c.data ?? []), ...(f.data ?? [])].map(x => x.cliente))].sort()
}
