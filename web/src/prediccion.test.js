import { test } from 'node:test'
import assert from 'node:assert/strict'
import { DIA, bajoMinimo, quePedir, ventasReales } from './prediccion.js'

test('qué pedir: lo que se acaba en menos de 30 días', () => {
  const hoy = Date.UTC(2027, 5, 1)
  const hace = d => new Date(hoy - d * DIA).toISOString()
  const productos = [{ codigo: 'A', stock: 2 }, { codigo: 'B', stock: 100 }, { codigo: 'C', stock: 0 }, { codigo: 'D', stock: 1 }]
  const ventas = [
    { codigo: 'A', cantidad: 9, fecha: hace(10) }, // 9 en 90 días = 0,1 por día: 2 alcanzan 20 días
    { codigo: 'B', cantidad: 9, fecha: hace(10) }, // 100 alcanzan 1000 días: no sale
    { codigo: 'C', cantidad: 3, fecha: hace(5) }, // agotado: primero
    { codigo: 'D', cantidad: 50, fecha: hace(200) }, // venta vieja: no cuenta
  ]
  const r = quePedir(productos, ventas, { hoy })
  assert.deepEqual(r.map(p => p.codigo), ['C', 'A'])
  assert.equal(Math.round(r[1].alcanza), 20)
  assert.equal(r[1].porMes, 3)
})

test('qué pedir: bajo el mínimo, aunque no haya ventas', () => {
  const productos = [{ codigo: 'F', stock: 4, stock_minimo: 10 }, { codigo: 'G', stock: 2, stock_minimo: 2 }, { codigo: 'H', stock: 1 }]
  assert.deepEqual(quePedir(productos, [], { conVentas: false }).map(p => p.codigo), ['F'])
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
