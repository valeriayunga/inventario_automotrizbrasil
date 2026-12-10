import { test } from 'node:test'
import assert from 'node:assert/strict'
import { posiciones, busquedaPar, elegirPar } from './posicion.js'

test('posición desde el nombre', () => {
  assert.deepEqual(posiciones('AMORTIGUADOR DELANTERO 1721 COFAP 12448Y'), ['del'])
  assert.deepEqual(posiciones('BOCIN PAQUETE POST. BIMETAL 30*35*80'), ['post'])
  assert.deepEqual(posiciones('BOCIN MARTILLO DELANTERO/POSTERIOR VW17210'), ['del', 'post'])
  assert.deepEqual(posiciones('BANDA 8PK1290 VW 9/150'), [])
})

test('texto para buscar la pareja', () => {
  assert.equal(busquedaPar('BOCIN BARRA ESTABILIZADORA DELANTERA VW 17210 REI R-603'), 'BOCIN BARRA ESTABILIZADORA')
  assert.equal(busquedaPar('BOCIN MARTILLO DELANTERO/POSTERIOR VW17210'), null)
})

test('elige la pareja del mismo carro', () => {
  const c = [
    { nombre: 'AMORTIGUADOR POSTERIOR 1318 COFAP 45006..Y', etiquetas: ['carro:Mercedes 1318', 'carro:Mercedes (todos)'] },
    { nombre: 'AMORTIGUADOR POSTERIOR 1721 COFAP 45136', etiquetas: ['carro:Mercedes 1721', 'carro:Mercedes (todos)'] },
    { nombre: 'AMORTIGUADOR DELANTERO 1720 COFAP L12770', etiquetas: ['carro:Mercedes 1720', 'carro:Mercedes (todos)'] },
  ]
  const del1721 = { nombre: 'AMORTIGUADOR DELANTERO 1721 COFAP 12448Y', etiquetas: ['carro:Mercedes 1721', 'carro:Mercedes (todos)'] }
  assert.equal(elegirPar(del1721, c), c[1])
  // Otro carro (aunque coincida la marca o una medida): no es pareja.
  assert.equal(elegirPar({ nombre: 'AMORTIGUADOR DELANTERO SCANIA COFAP 1721', etiquetas: ['carro:Scania (todos)'] }, c), null)
})
