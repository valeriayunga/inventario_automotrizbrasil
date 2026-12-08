// Suma o resta unidades; con 0 unidades el producto sale del carrito.
export function cambiar(carrito, p, delta) {
  if (!carrito.some(i => i.codigo === p.codigo)) {
    if (delta <= 0) return carrito
    const { codigo, nombre, precio_1, precio_3 } = p
    return [...carrito, { codigo, nombre, precio_1, precio_3, cant: delta }]
  }
  return carrito
    .map(i => i.codigo === p.codigo ? { ...i, cant: i.cant + delta } : i)
    .filter(i => i.cant > 0)
}

// Si un producto no tiene precio especial (0), se usa el precio normal.
export const precio = (p, especial) => especial && p.precio_3 > 0 ? p.precio_3 : p.precio_1

export const total = (carrito, especial) => carrito.reduce((s, i) => s + precio(i, especial) * i.cant, 0)
