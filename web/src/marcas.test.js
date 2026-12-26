import assert from 'node:assert/strict'
import { test } from 'node:test'
import { contar, marcas, sistemas } from './marcas.js'

test('marcas: (todos) cuenta como la marca, los modelos no se repiten, sin etiqueta = Sin marca', () => {
  assert.deepEqual(marcas({ etiquetas: ['carro:Mercedes (todos)', 'carro:Mercedes 1721', 'sistema:Motor'] }), ['Mercedes'])
  assert.deepEqual(marcas({ etiquetas: ['carro:VW 9150', 'carro:VW (todos)', 'carro:Hino'] }), ['VW', 'Hino'])
  assert.deepEqual(marcas({ etiquetas: ['carro:Scania K360', 'carro:Scania K380', 'carro:Scania (todos)'] }), ['Scania'])
  assert.deepEqual(marcas({ etiquetas: null }), ['Sin marca'])
  assert.deepEqual(sistemas({ etiquetas: ['carro:Hino'] }), ['Sin sistema'])
})

test('contar ordena de mayor a menor', () => {
  const ps = [{ etiquetas: ['carro:Hino'] }, { etiquetas: ['carro:Scania'] }, { etiquetas: ['carro:Hino'] }]
  assert.deepEqual(contar(ps, marcas), [['Hino', 2], ['Scania', 1]])
})
