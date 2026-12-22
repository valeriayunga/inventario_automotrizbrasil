// Nombre corto para la etiqueta térmica: solo el repuesto y para qué carro, sin marca,
// país ni códigos ("RULIMAN CAUCHO CARDAN 1721 REI R-778R 45MM" → "RULIMAN CAUCHO CARDAN 1721").
// En Mercedes va solo el modelo (1721, 352/366); Hino, Scania, VW... sí llevan el nombre,
// y Hino y Scania también su tipo (HINO AK, SCANIA K380). Se quedan además la medida en mm si es
// una sola (67MM) y los grados de los termostatos (80C, 75ºC).
// Igual que nombreCorto() de la web (web/src/nombreCorto.js).
const _modelos = {
  '1113', '1313', '1318', '1419', '1525', '1620', '1636', '1720', '1721', //
  '1722', '1723', '1728', '1730', '1924', '1938', '2632', '352', '366',
  '17210', '17220', '17230', '17260', '9150', '13180', '15180', '24250',
};
const _carros = {
  'HINO', 'DUTRO', 'SCANIA', 'VW', 'VOLKSWAGEN', 'ISUZU', 'NPR', 'NKR', //
  'NHR', 'FORD', 'VOLVO', 'TOYOTA', 'MITSUBISHI', 'CANTER', 'FUSO',
  'KENWORTH', 'ACTROS', 'ATEGO', 'O500', 'YUTONG', 'SPRINTER', 'KRAFTER',
  'AXOR',
};
const _mercedes = {'MERCEDES', 'MB', 'BENZ'};
// Color, tamaño, forma, lado y sobremedida: distinguen repuestos casi iguales, siempre van en la etiqueta.
const _caracteristicas = {
  'NEGRO',
  'NEGRA',
  'ROJO',
  'ROJA',
  'AZUL',
  'BLANCO',
  'BLANCA',
  'GRIS',
  'VERDE',
  'AMARILLO',
  'AMARILLA',
  'CAFE',
  'NARANJA',
  'PLATEADO',
  'DORADO',
  'TRANSPARENTE',
  'GRANDE',
  'PEQUEÑO',
  'PEQUEÑA',
  'CORTO',
  'CORTA',
  'LARGO',
  'LARGA',
  'ANCHO',
  'ANCHA',
  'ALTO',
  'ALTA',
  'BAJO',
  'BAJA',
  'GRUESO',
  'GRUESA',
  'FINO',
  'FINA',
  'DELGADO',
  'DELGADA',
  'CROMADO',
  'CROMADA',
  'PLASTICO',
  'PLASTICA',
  'METAL',
  'METALICO',
  'METALICA',
  'BRONCE',
  'ALUMINIO',
  'CUADRADO',
  'CUADRADA',
  'REDONDO',
  'REDONDA',
  'CURVO',
  'CURVA',
  'RECTO',
  'RECTA',
  'LISO',
  'LISA',
  'DOBLE',
  'SENCILLO',
  'SENCILLA',
  'ARMADO',
  'ARMADA',
  'ANTIGUO',
  'ANTIGUA',
  'MODERNO',
  'MODERNA',
  'EXTERIOR',
  'INTERIOR',
  'DERECHO',
  'DERECHA',
  'IZQUIERDO',
  'IZQUIERDA',
  'DELANTERO',
  'DELANTERA',
  'POSTERIOR',
  'BUS',
  'CAMION',
};
final _sobremedida = RegExp(r'^(STD|0[.,](25|50|75)|1[.,]00)$');
const _fuera = {
  'BRASIL', 'BRASILERO', 'BRASILEÑO', 'BRASILERA', 'ITALIA', 'ITALIANO', //
  'ALEMAN', 'ALEMANIA', 'CHINO', 'CHINOS', 'CHINA', 'JAPON', 'JAPONES',
  'TAIWAN', 'ARGENTINA', 'MEXICO', 'USA', 'COLOMBIA', 'TURQUIA', 'INDIA',
  'EUROPEO', 'NACIONAL', 'IMPORTADO', 'ORIGINAL', 'GENUINO', 'TIPO',
};

final _separa = RegExp(r'[/-]');
// Tipos de Scania: cualquier K con 3 números (K124, K380); sin K, solo los de la tienda (360/410).
final _serieScania = RegExp(
    r'^(K\d{3}|310|360|380|410|460)([/-](K\d{3}|310|360|380|410|460))*$');
final _medida = RegExp(r'^\d+([.,]\d+)?MM$');
final _grados = RegExp(r'^\d{2,3}[º°]?C$');

// "1721", "352/366", "VW17210", "9150-17210": números de modelo.
bool _esModelo(String w) {
  final partes = w
      .replaceFirst(RegExp(r'^VW(?=\d)'), '')
      .split(_separa)
      .where((p) => p.isNotEmpty)
      .toList();
  return partes.isNotEmpty &&
      partes.every((p) => RegExp(r'^\d+$').hasMatch(p)) &&
      partes.any(_modelos.contains);
}

bool _esCarro(String w) => w.split(_separa).any(_carros.contains);
// 5TA CAJA, 1/2DA, 2DA/3RA/5TA, 1RA>6TA
bool _esOrden(String w) => RegExp(
        r'^(\d+(RA|DA|TA|TO|VA|NA|MA|ER|ERA)?[/>-])*\d+(RA|DA|TA|TO|VA|NA|MA|ER|ERA)$')
    .hasMatch(w);

String nombreCorto(String nombre, List<String> etiquetas) {
  final marcas = {
    for (final e in etiquetas)
      if (e.startsWith('marca:')) ...e.substring(6).toUpperCase().split(' '),
  };
  final palabras = nombre
      .toUpperCase()
      .replaceAllMapped(RegExp(r'VW(?=\d)'), (_) => 'VW ')
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final conModelo = palabras.any(_esModelo);
  final conCarro =
      conModelo || palabras.any((w) => _esCarro(w) || _mercedes.contains(w));
  final unaMedida = palabras.where(_medida.hasMatch).length == 1;
  final termostato = palabras.contains('TERMOSTATO');
  final scania = palabras.any((w) => w.split(_separa).contains('SCANIA'));
  final out = <String>[];
  var ultimo = -1;
  var hino = false, conMarca = false;
  for (final w in palabras) {
    if (w == '/' || w == '-') continue; // separador suelto: "352/366 / 101MM"
    if ((unaMedida && _medida.hasMatch(w)) ||
        (termostato && _grados.hasMatch(w))) {
      out.add(w);
      // Sin carro, después de la medida viene la marca o el código.
      if (!conCarro) break;
      if (conCarro) ultimo = out.length;
      hino = false;
      continue;
    }
    final serieHino =
        hino && RegExp(r'^[A-Z0-9]{1,3}(/[A-Z0-9]{1,4})*$').hasMatch(w);
    final serieScania =
        scania && _serieScania.hasMatch(w); // donde esté en el nombre
    if (_esModelo(w) ||
        _esCarro(w) ||
        (_mercedes.contains(w) && !conModelo) ||
        serieHino ||
        serieScania) {
      if (!out.contains(w)) out.add(w);
      ultimo = out.length;
      hino = w == 'HINO' || w == 'DUTRO' || serieHino;
      continue;
    }
    hino = false;
    if (RegExp(r'\d').hasMatch(w) && !_esOrden(w)) {
      // Sin carro: el primer número es la medida (BANDA 9380) si no vino después de la marca.
      if (!conCarro && out.isNotEmpty) {
        if (!conMarca) out.add(w);
        break;
      }
      continue;
    }
    if (marcas.contains(w)) {
      conMarca = true;
    } else if (!_fuera.contains(w) && !_mercedes.contains(w)) {
      out.add(w);
    }
  }
  // Lo que viene después del carro suele ser la marca y el código del proveedor...
  final r = ultimo > 0 ? out.sublist(0, ultimo) : out;
  // ...pero las características que se cortaron se agregan al final (una vez cada una).
  for (final w in palabras.map((w) => w.replaceAll(RegExp(r'[()]'), ''))) {
    if ((_caracteristicas.contains(w) ||
            _sobremedida.hasMatch(w) ||
            _esOrden(w)) &&
        !r.contains(w)) {
      r.add(w);
    }
  }
  return r.isEmpty ? nombre : r.join(' ');
}
