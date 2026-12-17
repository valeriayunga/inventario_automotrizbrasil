import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/nombre_corto.dart';

// Mismos casos que web/src/nombreCorto.test.js.
void main() {
  test('nombreCorto deja solo el repuesto y el carro', () {
    final casos = <List<dynamic>>[
      [
        'RULIMAN CAUCHO CARDAN 1721 REI R-778R 45MM',
        ['marca:REI'],
        'RULIMAN CAUCHO CARDAN 1721'
      ],
      [
        'PERNO CHISPEADOR ACEITE 352/366 INCODIESEL 01.06.0250',
        [],
        'PERNO CHISPEADOR ACEITE 352/366'
      ],
      [
        'RODELA ESPACIADORA 5TA CAJA VW17220 FS-6306 EATON 4301492',
        [],
        'RODELA ESPACIADORA 5TA CAJA VW 17220'
      ],
      [
        'RACHE DELANTERO DER HINO 14D HINO FS/SS/700 PAUL MASTER 47480-1680',
        [],
        'RACHE DELANTERO DER HINO 14D FS/SS/700'
      ],
      [
        'RETEN 154*175*13 RUEDA POSTERIOR HINO AK/GH/UD MUSASHI H3058',
        [],
        'RETEN RUEDA POSTERIOR HINO AK/GH/UD'
      ],
      [
        'BANDA MOTOR 10PK2474 SCANIA K360 - 410 GATES AMERICANA K100974',
        ['marca:Gates'],
        'BANDA MOTOR SCANIA'
      ],
      [
        'PISTA 55437 TIMKEN CONO VW17210 802603',
        ['marca:Timken'],
        'PISTA CONO VW 17210'
      ],
      [
        'TERMINAL DIRECCION DER/IZQ CORTO FORD-600 BUFFALO ES373LR',
        [],
        'TERMINAL DIRECCION DER/IZQ CORTO FORD-600'
      ],
      [
        'MOTOR PLUMAS 12V PEQUEÑO BRASILERO TIPO CAMION MTP024-R',
        [],
        'MOTOR PLUMAS 12V'
      ],
      ['FILTRO ACEITE MERCEDES BENZ', [], 'FILTRO ACEITE MERCEDES BENZ'],
      [
        'EMPAQUE CABEZOTE MERCEDES 352 ELRING',
        ['marca:Elring'],
        'EMPAQUE CABEZOTE 352'
      ],
      [
        'BANDA 9380 GATES 13A0965',
        ['marca:Gates'],
        'BANDA 9380'
      ],
      [
        'TERMINAL CAJA CAMBIOS IZQUIERDO FEBI 08770',
        ['marca:Febi'],
        'TERMINAL CAJA CAMBIOS IZQUIERDO'
      ],
      [
        'ALTERNADOR 24V HOKEN MERCEDES BENZ 14.001.046.050',
        ['marca:Hoken'],
        'ALTERNADOR MERCEDES BENZ'
      ],
      [
        'ACCES 4 CIRCUITOS AXOR CAMION 4140/O500 KNORR',
        ['marca:Knorr'],
        'ACCES CIRCUITOS AXOR CAMION 4140/O500'
      ],
      ['GMK606111U', [], 'GMK606111U'],
    ];
    for (final c in casos) {
      expect(nombreCorto(c[0], List<String>.from(c[1])), c[2], reason: c[0]);
    }
  });
}
