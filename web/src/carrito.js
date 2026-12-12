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

// Clientes del sistema (supabase/contactos.sql). Supabase entrega de a 1000 filas, por eso se pide por partes.
export async function clientes(supabase) {
  const todos = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await supabase.from('clientes').select('nombre,ruc,ciudad,telefono').order('nombre').range(desde, desde + 999)
    if (error) throw error
    todos.push(...data)
    if (data.length < 1000) return todos
  }
}

// Líneas de un fiado (Por cobrar): si el repuesto ya está, suma 1 en vez de repetirlo.
export const agregarLinea = (lineas, p) => lineas.some(l => l.codigo === p.codigo)
  ? lineas.map(l => l.codigo === p.codigo ? { ...l, cantidad: l.cantidad + 1 } : l)
  : [...lineas, { codigo: p.codigo, nombre: p.nombre, cantidad: 1, precio: Number(p.precio_1) }]

export const totalLineas = lineas => lineas.reduce((s, l) => s + l.cantidad * l.precio, 0)
