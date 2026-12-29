class Producto {
  final String codigo;
  final String nombre;
  final int stock;
  final double precio1;
  final double precio3;
  final String? descripcion;
  final String? imagenUrl;
  // 'carro:Mercedes 1721', 'marca:Mahle'...; las calcula Supabase (supabase/filtros.sql).
  final List<String> etiquetas;
  // Fotos además de la portada (imagenUrl); hasta 4 (supabase/fotos.sql).
  final List<String> fotos;
  // Código de barras del Excel (supabase/cbarras.sql); algunos no tienen.
  final String? cbarras;
  // Dónde está en el local: "M1-1-A" (supabase/ubicacion.sql, models/ubicacion.dart).
  final String? ubicacion;
  // Sin precio en el sistema: precio1 sale del costo + IVA 15% ÷ 0.85 (supabase/precio_calculado.sql).
  final bool precioCalculado;

  Producto({
    required this.codigo,
    required this.nombre,
    required this.stock,
    required this.precio1,
    required this.precio3,
    this.descripcion,
    this.imagenUrl,
    this.etiquetas = const [],
    this.fotos = const [],
    this.cbarras,
    this.ubicacion,
    this.precioCalculado = false,
  });

  // Portada primero y después las demás: lo que se ve en la ficha.
  List<String> get todasLasFotos =>
      [if (imagenUrl != null) imagenUrl!, ...fotos];

  factory Producto.fromMap(Map<String, dynamic> map) {
    final String? descCruda = map['descripcion']?.toString().trim();
    final String? imgCruda = map['imagen_url']?.toString().trim();

    return Producto(
      codigo: map['codigo']?.toString() ?? '',
      nombre: map['nombre']?.toString() ?? '',
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      precio1: (map['precio_1'] as num?)?.toDouble() ?? 0.0,
      precio3: (map['precio_3'] as num?)?.toDouble() ?? 0.0,
      descripcion:
          (descCruda != null && descCruda.isNotEmpty) ? descCruda : null,
      imagenUrl: (imgCruda != null && imgCruda.isNotEmpty) ? imgCruda : null,
      etiquetas: List<String>.from(map['etiquetas'] ?? const []),
      fotos: List<String>.from(map['fotos'] ?? const []),
      cbarras: map['cbarras'] as String?,
      ubicacion: map['ubicacion'] as String?,
      precioCalculado: map['precio_calculado'] == true,
    );
  }
  Producto copyWith({
    String? codigo,
    String? nombre,
    int? stock,
    double? precio1,
    double? precio3,
    String? descripcion,
    String? imagenUrl,
    List<String>? fotos,
    String? ubicacion,
    bool limpiarDescripcion = false,
    bool limpiarImagen = false,
  }) {
    return Producto(
      codigo: codigo ?? this.codigo,
      nombre: nombre ?? this.nombre,
      stock: stock ?? this.stock,
      precio1: precio1 ?? this.precio1,
      precio3: precio3 ?? this.precio3,
      descripcion:
          limpiarDescripcion ? null : (descripcion ?? this.descripcion),
      imagenUrl: limpiarImagen ? null : (imagenUrl ?? this.imagenUrl),
      etiquetas: etiquetas,
      fotos: fotos ?? this.fotos,
      cbarras: cbarras,
      ubicacion: ubicacion ?? this.ubicacion,
      precioCalculado: precioCalculado,
    );
  }
}
