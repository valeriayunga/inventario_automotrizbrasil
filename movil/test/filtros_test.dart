import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/filtros.dart';

bool hay(String patron, String nombre) =>
    RegExp(patron, caseSensitive: false).hasMatch(nombre);

void main() {
  test('1721 (Mercedes) y 17210 (VW) no se mezclan', () {
    expect(hay(carros['Mercedes 1721']!, 'FILTRO SECADOR 1721 MAHLE'), isTrue);
    expect(hay(carros['Mercedes 1721']!, 'EMPAQUE TAPAVALVULAS VW17210/9150'), isFalse);
    expect(hay(carros['VW 17210']!, 'EMPAQUE TAPAVALVULAS VW17210/9150'), isTrue);
    expect(hay(carros['VW 17210']!, 'FILTRO SECADOR 1721 MAHLE'), isFalse);
    // Un repuesto que sirve para los dos sale en ambos filtros.
    expect(hay(carros['Mercedes 1721']!, 'MACHO CARDAN 1721/VW17210 STAHL'), isTrue);
    expect(hay(carros['VW 17210']!, 'MACHO CARDAN 1721/VW17210 STAHL'), isTrue);
  });

  test('marcas como palabra completa', () {
    expect(hay(carros['Mercedes (todos)']!, 'PILOTO G360 MB'), isTrue);
    expect(hay(carros['Mercedes (todos)']!, 'BANDA MBX 20'), isFalse);
  });

  test('tipo = primera palabra', () {
    expect(hay(tipos['Pin']!, 'PIN PAQ POSTERIOR VW 17210'), isTrue);
    expect(hay(tipos['Pin']!, 'PISTA 3920 NTN'), isFalse);
    expect(hay(tipos['Piñón']!, 'PIÑON 4TA 19D G360'), isTrue);
    expect(hay(tipos['Válvula']!, 'VALVULAS COMPRESOR SCANIA'), isTrue);
    expect(hay(tipos['Retén']!, 'CHAPA RETEN 1721'), isFalse);
  });

  test('sistema por palabras del nombre', () {
    expect(hay(sistemas['Caja de cambios']!, 'SINCRONIZADO 2DA/3RA CAJA SCANIA'), isTrue);
    expect(hay(sistemas['Motor']!, 'CAMISA MOTOR 352/366 MAHLE'), isTrue);
    expect(hay(sistemas['Motor']!, 'BOMBA AGUA 1721 URBA'), isFalse);
  });
}
