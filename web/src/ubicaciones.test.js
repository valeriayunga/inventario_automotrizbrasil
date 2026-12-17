import { test } from 'node:test'
import assert from 'node:assert/strict'
import { LUGARES, juntar, separar, textoUbicacion } from './ubicaciones.js'

test('ubicación guardada <-> texto', () => {
  assert.equal(textoUbicacion('M3-4'), 'Estante 3 (del medio) · Nivel 4')
  assert.equal(textoUbicacion('M3-4-A'), 'Estante 3 (del medio) · Nivel 4 · Atrás')
  assert.equal(juntar('M3', 4, 'F'), 'M3-4-F')
  assert.equal(juntar('CO', null, null), 'CO')
  assert.equal(textoUbicacion('CO'), 'Pared de colgantes')
  assert.equal(textoUbicacion(null), null)
  assert.equal(textoUbicacion('Z9'), 'Z9')
  assert.equal(separar(juntar('B2', 6)).nivel, 6)
  assert.equal(separar(juntar('PU', null)).lugar.id, 'PU')
})

test('ids únicos y sin guion', () => {
  const ids = LUGARES.map(l => l.id)
  assert.equal(new Set(ids).size, ids.length)
  assert.ok(ids.every(id => !id.includes('-')))
})
