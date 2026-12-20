import 'package:material_ui/material_ui.dart';

// Aviso grande cuando la búsqueda no encuentra nada: camión averiado y letras rojas. Igual que la web (SinResultados.jsx).
class SinResultados extends StatelessWidget {
  final String titulo;
  final String ayuda;

  const SinResultados({super.key, required this.titulo, required this.ayuda});

  @override
  Widget build(BuildContext context) {
    // Con scroll: con el teclado abierto no entra completo en celulares chicos.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          border: Border.all(color: const Color(0xFFFCA5A5), width: 3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          spacing: 8,
          children: [
            Image.asset('assets/camion_averiado.webp', width: 220),
            Text(titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 26,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFB91C1C))),
            Text(ayuda,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, color: Color(0xFF7F1D1D))),
          ],
        ),
      ),
    );
  }
}
