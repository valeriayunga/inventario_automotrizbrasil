import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:inventario_app/models/producto.dart';
import 'package:inventario_app/pages/ubicacion_page.dart';

void main() {
  testWidgets('la ficha manda el repuesto al mapa de Ubicación', (t) async {
    t.view.physicalSize = const Size(1080, 4500);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: UbicacionPage()));
    verEnMapa.value = Producto(
        codigo: '00500',
        nombre: 'PULMON DE FRENO',
        stock: 4,
        precio1: 45,
        precio3: 40,
        ubicacion: 'M3-4-A');
    await t.pump();
    expect(find.text('PULMON DE FRENO'), findsOneWidget);
    expect(find.text('Estante 3 (del medio)'), findsOneWidget);
  });
}
