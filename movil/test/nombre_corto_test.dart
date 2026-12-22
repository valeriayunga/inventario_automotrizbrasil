import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/nombre_corto.dart';

// Mismos casos que web/src/nombreCorto.test.js.
void main() {
  test('nombreCorto deja solo el repuesto y el carro', () {
    final casos = <List<dynamic>>[
      [
        'RULIMAN CAUCHO CARDAN 1721 REI R-778R 45MM',
        ['marca:REI'],
        'RULIMAN CAUCHO CARDAN 1721 45MM' // una sola medida en mm: se queda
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
        'BANDA MOTOR SCANIA K360 410' // tipo de Scania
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
        'MOTOR PLUMAS 12V PEQUEÑO CAMION'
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
      [
        'BOCIN TEMPLADOR BARRA ESTABILIZADORA SCANIA 67MM DT1.32518',
        [],
        'BOCIN TEMPLADOR BARRA ESTABILIZADORA SCANIA 67MM'
      ],
      [
        'AMORTIGUADOR POSTERIOR SCANIA PUNTA/PUNTA K380 COFAP 45078',
        ['marca:Cofap'],
        'AMORTIGUADOR POSTERIOR SCANIA PUNTA/PUNTA K380'
      ],
      [
        'AUTOMATICO AUXILIAR 24V 1722/SCANIA ZM 291',
        [],
        'AUTOMATICO AUXILIAR 1722/SCANIA' // 24V y 291 no son tipos de Scania
      ],
      [
        'BOMBA ACEITE CAJA GR-801 SCANIA K124 - K380 EURO',
        [],
        'BOMBA ACEITE CAJA SCANIA K124 K380' // K con 3 números sí; 24V, 291 no
      ],
      [
        'TERMOSTATO SCANIA K380 75ºC / 80ºC DT 1.11196',
        ['marca:DT Spare Parts'],
        'TERMOSTATO SCANIA K380 75ºC 80ºC'
      ],
      [
        'TERMOSTATO 80C VW9150 ORIGINAL MWM 961007570106E',
        ['marca:MWM'],
        'TERMOSTATO 80C VW 9150'
      ],
      ['TERMOSTATO 71C VALCLEI 2236.71', [], 'TERMOSTATO 71C'],
      [
        'AUTOMATICO ARRANQUE 1721 28MT 24V LARGO ZM-2-818',
        ['marca:ZM'],
        'AUTOMATICO ARRANQUE 1721 LARGO'
      ],
      [
        'PULMON FRENO POSTERIOR 24/24 FORD SAP (NEGRO)',
        ['marca:SAP'],
        'PULMON FRENO POSTERIOR FORD NEGRO'
      ],
      [
        '1/2 LUNA CIGUEÑAL VW 17210 MWM 961003400067E STD',
        ['marca:MWM'],
        'LUNA CIGUEÑAL VW 17210 STD'
      ],
      [
        'ABRAZADERA 9/16*2 3/4*5 CUADRADA 9/16*72*125',
        [],
        'ABRAZADERA 9/16*2 CUADRADA'
      ],
      [
        'SINCRONIZADOR CAJA G360  2DA/3RA/5TA EURO 60.53.0148',
        ['marca:Euroricambi'],
        'SINCRONIZADOR CAJA G360 2DA/3RA/5TA' // marchas
      ],
      [
        'TOPE HORQUILLA 1RA>6TA VW 17210 EATON 227675-3004491',
        ['marca:Eaton'],
        'TOPE HORQUILLA 1RA>6TA VW 17210'
      ],
      [
        'BOCIN FRONTAL BRONCE 38MM METALAUTO 20007 38*43*48',
        [],
        'BOCIN FRONTAL BRONCE 38MM'
      ],
      [
        'CAMISA MOTOR 352/366 MAHLE BRASIL C48100 / 0.50 101MM EXTERIOR',
        ['marca:Mahle'],
        'CAMISA MOTOR 352/366 101MM 0.50 EXTERIOR'
      ],
    ];
    for (final c in casos) {
      expect(nombreCorto(c[0], List<String>.from(c[1])), c[2], reason: c[0]);
    }
  });
}
