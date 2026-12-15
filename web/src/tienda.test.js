import assert from 'node:assert/strict'
import { test } from 'node:test'
import { cedula, enlaceWhatsapp } from './tienda.js'

test('WhatsApp: celular de Ecuador con 593; fijo o vacío deja elegir contacto', () => {
  assert.equal(enlaceWhatsapp('099 179-7714', 'Hola'), 'https://wa.me/593991797714?text=Hola')
  assert.equal(enlaceWhatsapp('593991797714', 'a b'), 'https://wa.me/593991797714?text=a%20b')
  assert.equal(enlaceWhatsapp('2676463', 'Hola'), 'https://wa.me/?text=Hola')
  assert.equal(enlaceWhatsapp(null, 'Hola'), 'https://wa.me/?text=Hola')
})

test('cédula sin el 001 del RUC', () => {
  assert.equal(cedula('1100606365001'), '1100606365')
  assert.equal(cedula('1100606365'), '1100606365')
  assert.equal(cedula('1790016919002'), '1790016919002') // RUC de empresa: se deja igual
  assert.equal(cedula(null), '')
})
