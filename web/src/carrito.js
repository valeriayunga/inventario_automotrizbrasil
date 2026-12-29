export const dinero = n => '$' + Number(n).toFixed(2)

// Suma o resta unidades; con 0 unidades el producto sale del carrito.
// descuento solo cuenta cuando el producto entra nuevo (desde la ficha con el descuento activado).
export function cambiar(carrito, p, delta, descuento = false) {
  if (!carrito.some(i => i.codigo === p.codigo)) {
    if (delta <= 0) return carrito
    const { codigo, nombre, precio_1, precio_3, precio_calculado } = p
    return [...carrito, { codigo, nombre, precio_1, precio_3, precio_calculado, cant: delta, descuento }]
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
  items: carrito.map(i => ({ codigo: i.codigo, nombre: i.nombre, cant: i.cant, precio: precio(i), descuento: precio(i) !== i.precio_1, ...(i.precio_calculado && { calculado: true }) })),
  total: Math.round(total(carrito) * 100) / 100,
})

// Clientes del sistema (supabase/contactos.sql). Supabase entrega de a 1000 filas, por eso se pide por partes.
export async function clientes(supabase) {
  const todos = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await supabase.from('clientes').select('codigo,nombre,apodo,ruc,ciudad,telefono,email,direccion').order('nombre').range(desde, desde + 999)
    if (error) throw error
    todos.push(...data)
    if (data.length < 1000) return todos
  }
}

// Repuestos de una cotización o fiado: si ya está, suma 1 en vez de repetirlo.
// Con descuento (desde la ficha) usa el precio 3, si el repuesto lo tiene.
// El precio sale siempre del producto: nunca se edita a mano.
export const agregarItem = (items, p, descuento = false) => items.some(i => i.codigo === p.codigo)
  ? items.map(i => i.codigo === p.codigo ? { ...i, cant: i.cant + 1 } : i)
  : [...items, conDescuento({ codigo: p.codigo, nombre: p.nombre, cant: 1, ...(p.precio_calculado && { calculado: true }) }, p, descuento)]

// Pone el precio 1 o, con descuento, el precio 3 del producto (si no tiene precio 3, se queda el 1).
export const conDescuento = (item, p, descuento) => {
  const d = Boolean(descuento) && tieneDescuento(p)
  return { ...item, descuento: d, precio: Number(d ? p.precio_3 : p.precio_1) }
}

export const totalItems = items => Math.round(items.reduce((s, i) => s + i.cant * i.precio, 0) * 100) / 100

// Apodos por nombre de cliente (cotizaciones y fiados guardan el nombre): { nombre: apodo }.
export async function apodos(supabase, nombres) {
  if (!nombres.length) return {}
  const { data } = await supabase.from('clientes').select('nombre,apodo').in('nombre', nombres).not('apodo', 'is', null)
  return Object.fromEntries((data ?? []).map(c => [c.nombre, c.apodo]))
}

const simple = t => (t ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()

// Mismo teléfono aunque uno venga del WhatsApp (+593 99 778 9144) y el otro del sistema (0997789144):
// se comparan los últimos dígitos (hasta 8).
const digitos = t => (t ?? '').replace(/\D/g, '')
export function mismoTelefono(a, b) {
  const x = digitos(a), y = digitos(b), k = Math.min(8, x.length, y.length)
  return k >= 6 && x.slice(-k) === y.slice(-k)
}

// Busca clientes por nombre, apodo, cédula o teléfono (pegado del WhatsApp). Cada palabra escrita se busca por separado y en cualquier
// orden ("juan perez" encuentra a "PEREZ LOPEZ JUAN"). Primero los que EMPIEZAN con lo escrito, luego
// los que tienen palabras que empiezan así, y al final los que solo lo contienen; entre iguales, por nombre.
export function buscarClientes(lista, texto, max = 40) {
  const t = simple(texto).trim().replace(/\s+/g, ' ')
  if (!t) return []
  const palabras = t.split(' ')
  // WhatsApp pega el número con signos invisibles alrededor: basta con que no tenga letras.
  const telefono = !/\p{L}/u.test(t) && digitos(t).length >= 7
  const puesto = c => {
    if (telefono && mismoTelefono(t, c.telefono)) return 0
    const n = simple(`${c.nombre} ${c.apodo ?? ''} ${c.ruc ?? ''}`).replace(/\s+/g, ' ')
    if (!palabras.every(p => n.includes(p))) return -1
    if (n.startsWith(t) || simple(c.apodo).startsWith(t)) return 0
    const partes = n.split(' ')
    return palabras.every(p => partes.some(x => x.startsWith(p))) ? 1 : 2
  }
  return lista.map(c => [puesto(c), c]).filter(([p]) => p >= 0)
    .sort((a, b) => a[0] - b[0] || a[1].nombre.localeCompare(b[1].nombre))
    .slice(0, max).map(([, c]) => c)
}
