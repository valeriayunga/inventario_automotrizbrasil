import assert from 'node:assert/strict'
import { test } from 'node:test'
import { aCaja, armarDescripcion, deCaja, leerDescripcion } from './descripcion.js'

const texto = 'Retén de caja\n• Qué es: retén que sella el eje.\n• Medidas (85 x 105 mm):\n   ◦ 85 mm: diámetro interior\n   ◦ 105 mm: diámetro exterior\n• Dato útil: se pide por las medidas.'

test('leer y volver a armar (pasando por las cajas) da el mismo texto', () => {
  const d = leerDescripcion(texto)
  assert.equal(d.datos[1].clave, 'Medidas (85 x 105 mm)')
  const otra = d.datos.map(x => deCaja(x.clave, aCaja(x)))
  assert.equal(armarDescripcion(d.titulo, otra), texto)
})

test('texto a mano no es lista; datos vacíos no se guardan', () => {
  assert.equal(leerDescripcion('Percha A2, al fondo'), null)
  assert.equal(armarDescripcion('Filtro', [deCaja('Para', ' 1721 '), deCaja('Marca', '')]), 'Filtro\n• Para: 1721')
})
