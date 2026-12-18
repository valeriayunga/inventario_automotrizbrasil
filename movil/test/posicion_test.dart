import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/posicion.dart';
import 'package:inventario_app/models/producto.dart';

Producto _p(String nombre, List<String> etiquetas) => Producto(
    codigo: nombre,
    nombre: nombre,
    stock: 1,
    precio1: 1,
    precio3: 0,
    etiquetas: etiquetas);

void main() {
  test('posición desde el nombre', () {
    expect(posiciones('AMORTIGUADOR DELANTERO 1721 COFAP 12448Y'), ['del']);
    expect(posiciones('BOCIN PAQUETE POST. BIMETAL 30*35*80'), ['post']);
    expect(posiciones('BOCIN MARTILLO DELANTERO/POSTERIOR VW17210'),
        ['del', 'post']);
    expect(posiciones('SELLO VALVULA ADMISION/ESCAPE VW17210'), ['adm', 'esc']);
    expect(medida('CHAPA BANCADA 366 0.75 KS BRASIL/ALEMAN 77596630'), '0.75');
    expect(medida('RIN COMPRESOR 94MM STD MAHLE BRASIL A48030 (STD)'),
        '94 mm · STD');
    expect(medida('CAMISA COMPRESOR 88MM 1721 KNORR C63059-60'), '88 mm');
    expect(medida('PERNO GUIA 14MM*260 TMV1435 14*10 DELANTERO HINO'), isNull);
    expect(medida('FIJADOR ROSCAS 0.20 FL. OZ. LOCTITE 487232'), isNull);
    expect(medida('JGO PIN BOCIN FRONTAL 31.75 VW 9/150 VANNUCCI VA011 STD137'),
        isNull);
    expect(posiciones('BANDA 8PK1290 VW 9/150'), isEmpty);
  });

  test('texto para buscar la pareja', () {
    expect(
        busquedaPar('BOCIN BARRA ESTABILIZADORA DELANTERA VW 17210 REI R-603'),
        'BOCIN BARRA ESTABILIZADORA');
    expect(busquedaPar('BOCIN MARTILLO DELANTERO/POSTERIOR VW17210'), isNull);
  });

  test('elige la pareja del mismo carro', () {
    const mb = 'carro:Mercedes (todos)';
    final c = [
      _p('AMORTIGUADOR POSTERIOR 1318 COFAP 45006..Y',
          ['carro:Mercedes 1318', mb]),
      _p('AMORTIGUADOR POSTERIOR 1721 COFAP 45136',
          ['carro:Mercedes 1721', mb]),
      _p('AMORTIGUADOR DELANTERO 1720 COFAP L12770',
          ['carro:Mercedes 1720', mb]),
    ];
    expect(
        elegirPar(
            _p('AMORTIGUADOR DELANTERO 1721 COFAP 12448Y',
                ['carro:Mercedes 1721', mb]),
            c),
        c[1]);
    expect(
        elegirPar(
            _p('AMORTIGUADOR DELANTERO SCANIA COFAP 1721',
                ['carro:Scania (todos)']),
            c),
        isNull);
  });
}
