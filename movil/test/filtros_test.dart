import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/filtros.dart';

void main() {
  test('nombres de un grupo', () {
    expect(deGrupo(['carro:Scania', 'marca:Sabo', 'marca:SKF'], 'marca'),
        ['Sabo', 'SKF']);
  });

  test('carros para mostrar', () {
    expect(
        carrosDe([
          'carro:Mercedes 1721',
          'carro:Mercedes (todos)',
          'carro:VW 17210',
          'carro:VW (todos)',
          'marca:Stahl',
        ]),
        ['Mercedes 1721', 'VW 17210']);
    expect(carrosDe(['carro:Mercedes (todos)']), ['Mercedes']);
  });
}
