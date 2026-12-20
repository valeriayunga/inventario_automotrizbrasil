import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/pages/sin_resultados.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('el aviso entra en un celular chico con el teclado abierto',
      (t) async {
    t.view.physicalSize = const Size(320, 250);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: SinResultados(
                titulo: '¡No se encontró ese repuesto!', ayuda: 'Revisa'))));
    expect(find.text('¡No se encontró ese repuesto!'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
