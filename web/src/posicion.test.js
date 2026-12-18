import { test } from 'node:test'
import assert from 'node:assert/strict'
import { posiciones, busquedaPar, elegirPar, medida } from './posicion.js'

test('posición desde el nombre', () => {
  assert.deepEqual(posiciones('AMORTIGUADOR DELANTERO 1721 COFAP 12448Y'), ['del'])
  assert.deepEqual(posiciones('BOCIN PAQUETE POST. BIMETAL 30*35*80'), ['post'])
  assert.deepEqual(posiciones('BOCIN MARTILLO DELANTERO/POSTERIOR VW17210'), ['del', 'post'])
  assert.deepEqual(posiciones('SELLO VALVULA ADMISION/ESCAPE VW17210'), ['adm', 'esc'])
  assert.equal(medida('CHAPA BANCADA 366 0.75 KS BRASIL/ALEMAN 77596630'), '0.75')
  assert.equal(medida('RIN COMPRESOR 94MM STD MAHLE BRASIL A48030 (STD)'), '94 mm · STD')
  assert.equal(medida('CAMISA COMPRESOR 88MM 1721 KNORR C63059-60'), '88 mm')
  assert.equal(medida('RIN MOTOR 366 MAHLE N.O. Ø 97.50MM 00280NO'), '97.50 mm')
  assert.equal(medida('CAMISA MOTOR 352/366 MAHLE BRASIL C48100 / 1.50 102MM EXTERIOR'), '102 mm · 1.50')
  assert.equal(medida('PERNO GUIA 14MM*260 TMV1435 14*10 DELANTERO HINO'), null)
  assert.equal(medida('TERMINAL CAJA CAMBIOS DERECHO 10*1.50 HINO/ISUZU'), null)
  assert.equal(medida('JGO PIN BOCIN FRONTAL 45.65 VW17210 IRMA 110235001 (0.10) 12180'), '0.10')
  assert.equal(medida('FIJADOR ROSCAS 0.20 FL. OZ. LOCTITE 487232'), null)
  assert.equal(medida('JGO PIN BOCIN FRONTAL 31.75 VW 9/150 VANNUCCI VA011 STD137'), null)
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
