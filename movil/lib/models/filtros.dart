import 'package:flutter_dotenv/flutter_dotenv.dart';

// Las listas de filtros y los patrones viven en Supabase (supabase/filtros.sql),
// compartidos con la web. Aquí solo se leen las etiquetas que llegan con cada producto.

// Nombres de un grupo: deGrupo(['carro:Scania', 'marca:Sabo'], 'carro') -> ['Scania'].
List<String> deGrupo(List<String> etiquetas, String grupo) => [
      for (final e in etiquetas)
        if (e.startsWith('$grupo:')) e.substring(grupo.length + 1),
    ];

// Carros para mostrar: "Mercedes (todos)" se vuelve "Mercedes" y sobra si ya salió un modelo.
List<String> carrosDe(List<String> etiquetas) {
  final r = [
    for (final c in deGrupo(etiquetas, 'carro')) c.replaceAll(' (todos)', ''),
  ];
  return [
    for (final c in r)
      if (!r.any((o) => o.startsWith('$c '))) c
  ];
}

// Logo de la marca en Supabase Storage (productos/logos/): "VW 17210" -> vw.webp.
String logoDe(String carro) =>
    '${dotenv.env['SUPABASE_URL']}/storage/v1/object/public/productos/logos/'
    '${carro.split(' ').first.toLowerCase()}.webp';

// Logo de la marca del repuesto (productos/logos/marcas/), igual que en la web:
// "DT Spare Parts" -> dt-spare-parts.webp. Si no hay logo, la etiqueta muestra el ícono.
String logoMarca(String marca) =>
    '${dotenv.env['SUPABASE_URL']}/storage/v1/object/public/productos/logos/marcas/'
    '${marca.toLowerCase().replaceAll(RegExp(r'\s+'), '-')}.webp';
