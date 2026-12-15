import assert from 'node:assert/strict'
import { test } from 'node:test'
import { aCotizacion, buscarClientes, mismoTelefono, agregarItem, conDescuento, totalItems, alternarDescuento, cambiar, precio, total } from './carrito.js'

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
    items: [{ codigo: 'A1', nombre: 'Filtro', cant: 2, precio: 4, descuento: true }, { codigo: 'B2', nombre: 'Rin', cant: 3, precio: 1.1, descuento: false }],
    total: 11.3,
  })
})

test('fiado: repetir un repuesto suma 1 y el total multiplica cantidad por precio', () => {
  let l = agregarItem([], filtro)
  l = agregarItem(agregarItem(l, bujia), filtro)
  assert.deepEqual(l.map(x => [x.codigo, x.cant]), [['A1', 2], ['B2', 1]])
  assert.equal(totalItems(l), 2 * filtro.precio_1 + bujia.precio_1)
  assert.equal(agregarItem([], filtro, true)[0].precio, filtro.precio_3)
  assert.equal(agregarItem([], bujia, true)[0].precio, bujia.precio_1) // sin precio 3 se queda el normal
  const conD = conDescuento(l[0], filtro, true)
  assert.deepEqual([conD.precio, conD.descuento, conD.cant], [filtro.precio_3, true, 2])
  assert.equal(conDescuento(conD, filtro, false).precio, filtro.precio_1)
})

test('buscar clientes: primero los que empiezan con lo escrito', () => {
  const lista = [{ nombre: 'ABARCA LUIS', ruc: '110' }, { nombre: 'BRAVO ANA', ruc: '220' }, { nombre: 'CARLOS BENÍTEZ', ruc: '330' }]
  assert.deepEqual(buscarClientes(lista, 'b').map(c => c.nombre), ['BRAVO ANA', 'CARLOS BENÍTEZ', 'ABARCA LUIS'])
  assert.deepEqual(buscarClientes(lista, 'benitez').map(c => c.nombre), ['CARLOS BENÍTEZ'])
  assert.deepEqual(buscarClientes(lista, '22').map(c => c.nombre), ['BRAVO ANA'])
  assert.deepEqual(buscarClientes(lista, '  '), [])
  assert.deepEqual(buscarClientes([...lista, { nombre: 'ZAMORA PEDRO', apodo: 'El Gato' }], 'gato').map(c => c.nombre), ['ZAMORA PEDRO'])
  assert.equal(buscarClientes([{ nombre: 'ZAMORA PEDRO', apodo: 'Bocho' }, ...lista], 'bo')[0].nombre, 'ZAMORA PEDRO') // el apodo cuenta como inicio
  // Nombre y apellido en cualquier orden, con tildes o espacios de más.
  const gente = [{ nombre: 'PEREZ LOPEZ JUAN CARLOS' }, { nombre: 'JUANES  PEREZ ANA' }, { nombre: 'LOPEZ MARIA' }]
  assert.deepEqual(buscarClientes(gente, 'juan perez').map(c => c.nombre), ['JUANES  PEREZ ANA', 'PEREZ LOPEZ JUAN CARLOS'])
  assert.deepEqual(buscarClientes(gente, 'carlos  pérez').map(c => c.nombre), ['PEREZ LOPEZ JUAN CARLOS'])
  assert.deepEqual(buscarClientes(gente, 'lopez').map(c => c.nombre), ['LOPEZ MARIA', 'PEREZ LOPEZ JUAN CARLOS'])
})

test('buscarClientes encuentra por el teléfono copiado del WhatsApp', () => {
  const gente = [{ nombre: 'PEREZ JUAN', telefono: '0997789144' }, { nombre: 'LOJA ANA', telefono: '2571234' }, { nombre: 'RUIZ LUIS', ruc: '1104567890001' }]
  assert.deepEqual(buscarClientes(gente, '+593 99 778 9144').map(c => c.nombre), ['PEREZ JUAN'])
  assert.deepEqual(buscarClientes(gente, '\u202a+593\u00a099 778 9144\u202c').map(c => c.nombre), ['PEREZ JUAN']) // así lo copia WhatsApp
  assert.deepEqual(buscarClientes(gente, '+593 7 257 1234').map(c => c.nombre), ['LOJA ANA'])
  assert.deepEqual(buscarClientes(gente, '1104567890').map(c => c.nombre), ['RUIZ LUIS']) // la cédula sigue funcionando
  assert.ok(!mismoTelefono('0997789144', '0997789145'))
  assert.ok(!mismoTelefono('12345', '12345')) // muy corto para ser teléfono
})
