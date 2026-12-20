import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/pages/clientes_page.dart';

void main() {
  test('fuera de Loja: con ciudad y que no sea Loja', () {
    expect(fueraDeLoja({'ciudad': 'CATAMAYO'}), isTrue);
    expect(fueraDeLoja({'ciudad': ' loja '}), isFalse);
    expect(fueraDeLoja({'ciudad': ''}), isFalse);
    expect(fueraDeLoja({'ciudad': null}), isFalse);
  });
}
