import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/producto.dart';

class InventarioService {
  SupabaseClient get _db => Supabase.instance.client;

  // Cotizaciones (supabase/cotizaciones.sql), la más nueva primero.
  Future<List<Map<String, dynamic>>> cotizaciones() =>
      _db.from('cotizaciones').select().order('fecha', ascending: false);

  Future<void> guardarCotizacion(Map<String, Object> fila) =>
      _db.from('cotizaciones').insert(fila);

  Future<void> borrarCotizacion(int id) =>
      _db.from('cotizaciones').delete().eq('id', id);

  // Solo cambian los repuestos y el total (supabase/cotizaciones.sql); el precio sale del producto.
  Future<void> cambiarCotizacion(
          int id, List<Map<String, dynamic>> items, double total) =>
      _db
          .from('cotizaciones')
          .update({'items': items, 'total': total}).eq('id', id);

  // Precio 1 y precio 3 de hoy, para el descuento de las cotizaciones: {codigo: [p1, p3]}.
  Future<Map<String, List<double>>> precios(List<String> codigos) async {
    if (codigos.isEmpty) return {};
    final r = await _db
        .from('productos')
        .select('codigo,precio_1,precio_3')
        .inFilter('codigo', codigos);
    return {
      for (final p in r)
        p['codigo'] as String: [
          (p['precio_1'] as num).toDouble(),
          ((p['precio_3'] ?? 0) as num).toDouble()
        ],
    };
  }

  // Nombres de los repuestos por código: {codigo: nombre}.
  Future<Map<String, String>> nombres(List<String> codigos) async {
    if (codigos.isEmpty) return {};
    final r = await _db
        .from('productos')
        .select('codigo,nombre')
        .inFilter('codigo', codigos);
    return {for (final p in r) p['codigo'] as String: p['nombre'] as String};
  }

  // Apodos de los clientes (supabase/contactos.sql): {nombre: apodo}.
  Future<Map<String, String>> apodos(List<String> clientes) async {
    if (clientes.isEmpty) return {};
    final r = await _db
        .from('clientes')
        .select('nombre,apodo')
        .inFilter('nombre', clientes)
        .not('apodo', 'is', null);
    return {for (final c in r) c['nombre'] as String: c['apodo'] as String};
  }

  // Por cobrar (supabase/fiados.sql y abonos.sql): quién debe, lo fiado sin pagar y los abonos.
  Future<List<Map<String, dynamic>>> deudas() =>
      _db.from('deudas').select().order('debe', ascending: false);
  Future<List<Map<String, dynamic>>> fiadosPendientes() =>
      _db.from('fiados').select().isFilter('pagado_el', null);
  Future<List<Map<String, dynamic>>> abonos() => _db.from('abonos').select();

  Future<void> fiar(List<Map<String, Object>> filas) =>
      _db.from('fiados').insert(filas);
  Future<void> abonar(String cliente, double monto) =>
      _db.from('abonos').insert({'cliente': cliente, 'monto': monto});

  // Manda la etiqueta de envío a la compu de la impresora (supabase/impresiones.sql).
  // chica: la pequeña (10 cm de ancho), igual que en la web. Solo se manda si es chica,
  // así la grande sigue saliendo aunque falte la columna (supabase/impresiones.sql).
  // proveedor: la hoja muestra el RUC entero (para devolverle repuestos); solo se manda si es true.
  Future<void> mandarImprimir(String nombre, String? ruc, String destino,
          {bool chica = false, bool proveedor = false}) =>
      _db.from('impresiones').insert({
        'nombre': nombre,
        'ruc': ruc,
        'destino': destino,
        if (chica) 'chica': true,
        if (proveedor) 'proveedor': true,
      });

  // Etiqueta térmica de producto: tipo 'pequena' (1 etiqueta) o 'grande' (2 etiquetas).
  Future<void> mandarEtiqueta(
          String codigo, String nombre, String tipo, int copias) =>
      _db.from('impresiones').insert({
        'tipo': tipo,
        'codigo': codigo,
        'nombre': nombre,
        'copias': copias,
      });

  // Supabase entrega de a 1000 filas: se piden por partes hasta que no haya más.
  Future<List<Map<String, dynamic>>> _todas(
      String tabla, String columnas, String orden) async {
    final todas = <Map<String, dynamic>>[];
    for (var desde = 0;; desde += 1000) {
      final lote = await _db
          .from(tabla)
          .select(columnas)
          .order(orden)
          .range(desde, desde + 999);
      todas.addAll(lote);
      if (lote.length < 1000) return todas;
    }
  }

  // Para el Resumen (igual que el Dashboard de la web).
  Future<List<Map<String, dynamic>>> productosResumen() => _todas(
      'productos',
      'codigo,nombre,stock,costo_promedio,precio_1,etiquetas,stock_minimo',
      'codigo');

  // Ventas de las facturas del SRI y, antes de la primera factura, las deducidas del stock
  // (igual que ventasReales en la web: así no se cuentan dos veces).
  Future<List<Map<String, dynamic>>> ventas() async {
    final todas =
        await _todas('ventas', 'fecha,codigo,cantidad,precio,origen', 'id');
    final facturas = todas.where((v) => v['origen'] == 'factura');
    if (facturas.isEmpty) return todas;
    final desde = facturas
        .map((v) => DateTime.parse(v['fecha']))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return todas
        .where((v) =>
            v['origen'] == 'factura' ||
            DateTime.parse(v['fecha']).isBefore(desde))
        .toList();
  }

  static const _columnasProducto =
      'codigo,nombre,stock,precio_1,precio_3,descripcion,imagen_url,etiquetas,fotos,cbarras,ubicacion,precio_calculado';

  // Repuestos guardados en un lugar del local ("M3" trae M3, M3-4, M3-4-A...).
  Future<List<Producto>> productosEn(String lugar) async {
    final filas = await _db
        .from('productos')
        .select(_columnasProducto)
        .or('ubicacion.eq.$lugar,ubicacion.like.$lugar-*')
        .order('ubicacion')
        .order('nombre')
        .limit(500);
    return filas.map(Producto.fromMap).toList();
  }

  // Solo se puede cambiar la ubicación (supabase/minimo.sql da el permiso), nunca el precio.
  Future<void> guardarUbicacion(String codigo, String ubicacion) => _db
      .from('productos')
      .update({'ubicacion': ubicacion}).eq('codigo', codigo);

  // Clientes del sistema (supabase/contactos.sql). Supabase entrega de a 1000 filas, por eso va por partes.
  Future<List<Map<String, dynamic>>> clientes() => _todas(
      'clientes', 'nombre,apodo,ruc,ciudad,telefono,direccion', 'nombre');

  // Proveedores del programa de facturación (supabase/contactos.sql), marcados con proveedor: true.
  Future<List<Map<String, dynamic>>> proveedores() async => [
        for (final p in await _todas(
            'proveedores', 'nombre,ruc,ciudad,telefono,direccion', 'nombre'))
          {...p, 'proveedor': true}
      ];

  String get _urlBase => dotenv.env['SUPABASE_URL']!;
  String get _anonKey => dotenv.env['SUPABASE_ANON_KEY']!;
  // Token del usuario con sesión: las reglas de Supabase solo dejan pasar a usuarios logueados.
  // Al abrir la app la sesión guardada puede estar vencida (dura 1 hora) y Supabase la
  // renueva en segundo plano; sin esperar, la primera búsqueda fallaba con "JWT expired".
  Future<void> _sesionVigente() async {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession?.isExpired ?? false) await auth.refreshSession();
  }

  String get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken ?? _anonKey;

  Map<String, String> get _headersJson => {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_token',
        'Content-Type': 'application/json',
        'Prefer': 'return=representation',
      };

  // Listas de filtros por grupo ('carro', 'sistema', 'tipo'...), de supabase/filtros.sql.
  Future<Map<String, List<String>>> cargarFiltros() async {
    await _sesionVigente();
    final uri = Uri.parse('$_urlBase/rest/v1/filtros')
        .replace(queryParameters: {'select': 'grupo,nombre', 'order': 'orden'});
    final res = await http.get(uri, headers: {
      'apikey': _anonKey,
      'Authorization': 'Bearer $_token',
    });
    if (res.statusCode != 200) {
      throw Exception('Error ${res.statusCode}: ${res.body}');
    }
    final r = <String, List<String>>{};
    for (final f in jsonDecode(res.body) as List) {
      (r[f['grupo']] ??= []).add(f['nombre']);
    }
    return r;
  }

  // etiquetas: las elegidas en los filtros ('carro:Scania'...), se cumplen todas a la vez.
  Future<List<Producto>> buscarProductos(String query,
      {List<String> etiquetas = const []}) async {
    await _sesionVigente();
    final textoBusqueda = query.trim();

    final params = <String, String>{
      'select': _columnasProducto,
      'limit': '200',
      if (etiquetas.isNotEmpty)
        'etiquetas': 'cs.{${etiquetas.map((e) => '"$e"').join(',')}}',
    };

    // Con texto se usa la función de supabase/buscar.sql, que tolera errores
    // y ordena por parecido; sin texto, primero los más vendidos (supabase/catalogo_orden.sql), igual que la web.
    final Uri uri;
    if (textoBusqueda.isEmpty) {
      params['order'] = 'vendidos.desc,nombre.asc,codigo.asc';
      uri = Uri.parse('$_urlBase/rest/v1/productos_por_venta')
          .replace(queryParameters: params);
    } else {
      params['q'] = textoBusqueda;
      uri = Uri.parse('$_urlBase/rest/v1/rpc/buscar_productos')
          .replace(queryParameters: params);
    }

    final res = await http.get(
      uri,
      headers: {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_token',
      },
    );

    if (res.statusCode != 200) {
      throw Exception('Error ${res.statusCode}: ${res.body}');
    }

    final List<dynamic> data = jsonDecode(res.body);
    return data
        .map((item) => Producto.fromMap(item as Map<String, dynamic>))
        .toList();
  }

  // Cuenta sin descargar los productos: Supabase devuelve el total en Content-Range.
  Future<int> contarProductos([Map<String, String> filtro = const {}]) async {
    await _sesionVigente();
    final uri = Uri.parse('$_urlBase/rest/v1/productos')
        .replace(queryParameters: {'select': 'codigo', ...filtro});
    final res = await http.head(uri, headers: {
      'apikey': _anonKey,
      'Authorization': 'Bearer $_token',
      'Prefer': 'count=exact',
    });
    final rango = res.headers['content-range'];
    if (res.statusCode >= 300 || rango == null) {
      throw Exception('Error ${res.statusCode} al contar');
    }
    return int.parse(rango.split('/').last);
  }

  Future<String> subirImagenProducto({
    required String codigo,
    required Uint8List bytes,
  }) async {
    await _sesionVigente();
    // Cada foto con su propio nombre ({codigo}/{hora}.jpg): una nueva ya no reemplaza a otra.
    final version = DateTime.now().millisecondsSinceEpoch;
    final rutaArchivo = '$codigo/$version.jpg';
    final uri = Uri.parse('$_urlBase/storage/v1/object/productos/$rutaArchivo');

    final res = await http.post(
      uri,
      headers: {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_token',
        'Content-Type': 'image/jpeg',
      },
      body: bytes,
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Error al subir imagen (${res.statusCode}): ${res.body}');
    }

    return '$_urlBase/storage/v1/object/public/productos/$rutaArchivo';
  }

  Future<Producto> actualizarDetalleProducto({
    required Producto productoActual,
    String? nuevaDescripcion,
    required List<String> fotos, // portada primero; vacía = sin foto
  }) async {
    await _sesionVigente();
    final descLimpia = nuevaDescripcion?.trim();
    final valorDesc =
        (descLimpia != null && descLimpia.isNotEmpty) ? descLimpia : null;
    final valorImg = fotos.isEmpty ? null : fotos.first;
    final demas = fotos.skip(1).toList();

    final uri = Uri.parse(
      '$_urlBase/rest/v1/productos?codigo=eq.${Uri.encodeComponent(productoActual.codigo)}',
    );

    final res = await http.patch(
      uri,
      headers: _headersJson,
      body: jsonEncode({
        'descripcion': valorDesc,
        'imagen_url': valorImg,
        'fotos': demas,
      }),
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Error al guardar (${res.statusCode}): ${res.body}');
    }

    return productoActual.copyWith(
      descripcion: valorDesc,
      imagenUrl: valorImg,
      fotos: demas,
      limpiarDescripcion: valorDesc == null,
      limpiarImagen: valorImg == null,
    );
  }
}
