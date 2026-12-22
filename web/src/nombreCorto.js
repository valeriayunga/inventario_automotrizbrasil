// Nombre corto para la etiqueta térmica: solo el repuesto y para qué carro, sin marca,
// país ni códigos ("RULIMAN CAUCHO CARDAN 1721 REI R-778R 45MM" → "RULIMAN CAUCHO CARDAN 1721").
// En Mercedes va solo el modelo (1721, 352/366); Hino, Scania, VW... sí llevan el nombre,
// y Hino y Scania también su tipo (HINO AK, SCANIA K380). Se quedan además la medida en mm si es
// una sola (67MM) y los grados de los termostatos (80C, 75ºC).
// Igual que nombreCorto() del celular (movil/lib/models/nombre_corto.dart).
const MODELOS = new Set(['1113', '1313', '1318', '1419', '1525', '1620', '1636', '1720', '1721', '1722', '1723', '1728', '1730', '1924', '1938', '2632', '352', '366', '17210', '17220', '17230', '17260', '9150', '13180', '15180', '24250'])
const CARROS = new Set(['HINO', 'DUTRO', 'SCANIA', 'VW', 'VOLKSWAGEN', 'ISUZU', 'NPR', 'NKR', 'NHR', 'FORD', 'VOLVO', 'TOYOTA', 'MITSUBISHI', 'CANTER', 'FUSO', 'KENWORTH', 'ACTROS', 'ATEGO', 'O500', 'YUTONG', 'SPRINTER', 'KRAFTER', 'AXOR'])
const MERCEDES = new Set(['MERCEDES', 'MB', 'BENZ'])
// Color, tamaño, forma, lado y sobremedida: distinguen repuestos casi iguales, siempre van en la etiqueta.
const CARACTERISTICAS = new Set(['NEGRO', 'NEGRA', 'ROJO', 'ROJA', 'AZUL', 'BLANCO', 'BLANCA', 'GRIS', 'VERDE', 'AMARILLO', 'AMARILLA', 'CAFE', 'NARANJA', 'PLATEADO', 'DORADO', 'TRANSPARENTE', 'GRANDE', 'PEQUEÑO', 'PEQUEÑA', 'CORTO', 'CORTA', 'LARGO', 'LARGA', 'ANCHO', 'ANCHA', 'ALTO', 'ALTA', 'BAJO', 'BAJA', 'GRUESO', 'GRUESA', 'FINO', 'FINA', 'DELGADO', 'DELGADA', 'CROMADO', 'CROMADA', 'PLASTICO', 'PLASTICA', 'METAL', 'METALICO', 'METALICA', 'BRONCE', 'ALUMINIO', 'CUADRADO', 'CUADRADA', 'REDONDO', 'REDONDA', 'CURVO', 'CURVA', 'RECTO', 'RECTA', 'LISO', 'LISA', 'DOBLE', 'SENCILLO', 'SENCILLA', 'ARMADO', 'ARMADA', 'ANTIGUO', 'ANTIGUA', 'MODERNO', 'MODERNA', 'EXTERIOR', 'INTERIOR', 'DERECHO', 'DERECHA', 'IZQUIERDO', 'IZQUIERDA', 'DELANTERO', 'DELANTERA', 'POSTERIOR', 'BUS', 'CAMION'])
const SOBREMEDIDA = /^(STD|0[.,](25|50|75)|1[.,]00)$/
const FUERA = new Set(['BRASIL', 'BRASILERO', 'BRASILEÑO', 'BRASILERA', 'ITALIA', 'ITALIANO', 'ALEMAN', 'ALEMANIA', 'CHINO', 'CHINOS', 'CHINA', 'JAPON', 'JAPONES', 'TAIWAN', 'ARGENTINA', 'MEXICO', 'USA', 'COLOMBIA', 'TURQUIA', 'INDIA', 'EUROPEO', 'NACIONAL', 'IMPORTADO', 'ORIGINAL', 'GENUINO', 'TIPO'])

// "1721", "352/366", "VW17210", "9150-17210": números de modelo.
const esModelo = w => {
  const partes = w.replace(/^VW(?=\d)/, '').split(/[/-]/).filter(Boolean)
  return partes.length > 0 && partes.every(p => /^\d+$/.test(p)) && partes.some(p => MODELOS.has(p))
}
const esCarro = w => w.split(/[/-]/).some(p => CARROS.has(p)) // FORD-600, 4140/O500
// Tipos de Scania: cualquier K con 3 números (K124, K380); sin K, solo los de la tienda (360/410).
const SERIE_SCANIA = /^(K\d{3}|310|360|380|410|460)([/-](K\d{3}|310|360|380|410|460))*$/
const MEDIDA = /^\d+([.,]\d+)?MM$/
const GRADOS = /^\d{2,3}[º°]?C$/
const esOrden = w => /^(\d+(RA|DA|TA|TO|VA|NA|MA|ER|ERA)?[/>-])*\d+(RA|DA|TA|TO|VA|NA|MA|ER|ERA)$/.test(w) // 5TA CAJA, 1/2DA, 2DA/3RA/5TA, 1RA>6TA

export function nombreCorto(nombre, etiquetas = []) {
  const marcas = new Set(etiquetas.filter(e => e.startsWith('marca:')).flatMap(e => e.slice(6).toUpperCase().split(' ')))
  const palabras = nombre.toUpperCase().replace(/VW(?=\d)/g, 'VW ').split(/\s+/).filter(Boolean)
  const conModelo = palabras.some(esModelo)
  const conCarro = conModelo || palabras.some(w => esCarro(w) || MERCEDES.has(w))
  const unaMedida = palabras.filter(w => MEDIDA.test(w)).length === 1
  const termostato = palabras.includes('TERMOSTATO')
  const scania = palabras.some(w => w.split(/[/-]/).includes('SCANIA'))
  const out = []
  let ultimo = -1, hino = false, conMarca = false
  for (const w of palabras) {
    if (w === '/' || w === '-') continue // separador suelto: "352/366 / 101MM"
    if ((unaMedida && MEDIDA.test(w)) || (termostato && GRADOS.test(w))) {
      out.push(w)
      if (!conCarro) break // sin carro, después de la medida viene la marca o el código
      if (conCarro) ultimo = out.length
      hino = false
      continue
    }
    const serieHino = hino && /^[A-Z0-9]{1,3}(\/[A-Z0-9]{1,4})*$/.test(w) // HINO AK/GH/UD, HINO 14D
    const serieScania = scania && SERIE_SCANIA.test(w) // donde esté en el nombre
    if (esModelo(w) || esCarro(w) || (MERCEDES.has(w) && !conModelo) || serieHino || serieScania) {
      if (!out.includes(w)) out.push(w)
      ultimo = out.length
      hino = w === 'HINO' || w === 'DUTRO' || serieHino
      continue
    }
    hino = false
    if (/\d/.test(w) && !esOrden(w)) {
      // Sin carro: el primer número es la medida (BANDA 9380) si no vino después de la marca; ahí se corta.
      if (!conCarro && out.length) { if (!conMarca) out.push(w); break }
      continue
    }
    if (marcas.has(w)) conMarca = true
    else if (!FUERA.has(w) && !MERCEDES.has(w)) out.push(w)
  }
  // Lo que viene después del carro suele ser la marca y el código del proveedor...
  const r = (ultimo > 0 ? out.slice(0, ultimo) : out)
  // ...pero las características que se cortaron se agregan al final (una vez cada una).
  for (const w of palabras.map(w => w.replace(/[()]/g, ''))) {
    if ((CARACTERISTICAS.has(w) || SOBREMEDIDA.test(w) || esOrden(w)) && !r.includes(w)) r.push(w)
  }
  return r.join(' ') || nombre // si no queda nada, el nombre tal cual
}
