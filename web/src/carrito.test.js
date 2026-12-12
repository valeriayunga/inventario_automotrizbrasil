import assert from 'node:assert/strict'
import { test } from 'node:test'
import { aCotizacion, elegirCliente, alternarDescuento, cambiar, precio, total } from './carrito.js'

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

test('la cotización guarda el precio usado (con descuento) y el total', () => {
  const c = cambiar(cambiar([], filtro, 2, true), { codigo: 'B2', nombre: 'Rin', precio_1: 1.1, precio_3: 0 }, 3)
  assert.deepEqual(aCotizacion('  Taller Luis ', c), {
    cliente: 'Taller Luis',
    items: [{ codigo: 'A1', nombre: 'Filtro', cant: 2, precio: 4 }, { codigo: 'B2', nombre: 'Rin', cant: 3, precio: 1.1 }],
    total: 11.3,
  })
})

test('solo se guarda un cliente de la lista, por nombre o cédula', () => {
  const lista = [{ nombre: 'JUAN PEREZ', ruc: '1100606365001', ciudad: 'Loja' }]
  assert.equal(elegirCliente(lista, ' juan perez ').nombre, 'JUAN PEREZ')
  assert.equal(elegirCliente(lista, '1100606365001').nombre, 'JUAN PEREZ')
  assert.equal(elegirCliente(lista, 'Juan'), undefined)
})
