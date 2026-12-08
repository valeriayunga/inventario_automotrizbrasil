import assert from 'node:assert/strict'
import { test } from 'node:test'
import { cambiar, precio, total } from './carrito.js'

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

test('total con precio normal y especial', () => {
  const c = cambiar(cambiar(cambiar([], filtro, 1), filtro, 1), bujia, 1)
  assert.equal(total(c, false), 13.5)
  assert.equal(total(c, true), 11.5) // la bujía no tiene precio especial: usa el normal
  assert.equal(precio(bujia, true), 3.5)
})
