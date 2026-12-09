import assert from 'node:assert/strict'
import { test } from 'node:test'
import { alternarDescuento, cambiar, precio, total } from './carrito.js'

const filtro = { codigo: 'A1', nombre: 'Filtro', precio_1: 5, precio_3: 4, stock: 9 }
const bujia = { codigo: 'B2', nombre: 'Bujía', precio_1: 3.5, precio_3: 0, stock: 2 }

test('agregar, sumar y quitar unidades', () => {
  let c = cambiar([], filtro, 1)
  c = cambiar(c, filtro, 1)
  c = cambiar(c, bujia, 1)
  assert.deepEqual(c.map(i => [i.codigo, i.cant]), [['A1', 2], ['B2', 1]])
  c = cambiar(c, bujia, -1)
  assert.deepEqual(c.map(i => i.codigo), ['A1'])
  assert.deepEqual(cambiar([], filtro, -1), [])
})

test('descuento solo en los productos marcados', () => {
  let c = cambiar(cambiar(cambiar([], filtro, 1), filtro, 1), bujia, 1)
  assert.equal(total(c), 13.5)
  c = alternarDescuento(c, 'A1')
  assert.equal(total(c), 11.5) // 2 filtros a $4 + bujía a $3.5
  c = alternarDescuento(c, 'B2')
  assert.equal(precio(c[1]), 3.5) // la bujía no tiene descuento: se queda el precio normal
  c = alternarDescuento(c, 'A1')
  assert.equal(total(c), 13.5)
})

test('agregar desde la ficha con el descuento ya activado', () => {
  assert.equal(precio(cambiar([], filtro, 1, true)[0]), 4)
  assert.equal(precio(cambiar([], bujia, 1, true)[0]), 3.5) // sin precio 3 se queda el normal
})
