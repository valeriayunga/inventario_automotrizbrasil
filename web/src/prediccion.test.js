import { test } from 'node:test'
import assert from 'node:assert/strict'
import { bajoMinimo, otroMes, sugerirPedido, ventasReales } from './prediccion.js'

test('sugerencia de pedido: lo vendido en el mes o el anterior, menos lo que hay; caros solo 1', () => {
  const productos = [
    { codigo: 'A', stock: 2, precio_1: 10 }, // vendió 5 en dic: pedir 3
    { codigo: 'B', stock: 9, precio_1: 10 }, // alcanza
    { codigo: 'C', stock: -1, precio_1: 10 }, // vendió 4 en nov y 1 en dic: pedir 4
    { codigo: 'D', stock: 0, precio_1: 500 }, // caro: solo 1
    { codigo: 'E', stock: 1, precio_1: 500 }, // caro y ya hay 1
    { codigo: 'F', stock: 4, stock_minimo: 10, precio_1: 10 }, // bajo el mínimo sin ventas: pedir 6
    { codigo: 'G', stock: 0, precio_1: 10 }, // solo vendió en octubre: no cuenta
  ]
  const ventas = [['A', 5, '2026-12-03'], ['B', 9, '2026-12-03'], ['C', 4, '2026-11-20'], ['C', 1, '2026-12-01'],
    ['D', 3, '2026-12-02'], ['E', 2, '2026-12-02'], ['G', 7, '2026-10-02']].map(([codigo, cantidad, fecha]) => ({ codigo, cantidad, fecha }))
  const r = Object.fromEntries(sugerirPedido(productos, ventas, '2026-12').map(p => [p.codigo, p.pedir]))
  assert.deepEqual(r, { A: 3, C: 4, D: 1, F: 6 })
  assert.equal(otroMes('2027-01', -1), '2026-12')
  assert.equal(bajoMinimo({ stock: 0, stock_minimo: 1 }), true)
  assert.equal(bajoMinimo({ stock: 0, stock_minimo: null }), false)
})

test('ventas reales: desde la primera factura no cuentan las del stock', () => {
  const ventas = [
    { codigo: 'A', origen: 'stock', fecha: '2026-11-20T10:00:00Z' },
    { codigo: 'B', origen: 'stock', fecha: '2026-12-05T10:00:00Z' },
    { codigo: 'C', origen: 'factura', fecha: '2026-12-01' },
  ]
  assert.deepEqual(ventasReales(ventas).map(v => v.codigo), ['A', 'C'])
  assert.equal(ventasReales(ventas.slice(0, 2)).length, 2) // sin facturas, todas
})
