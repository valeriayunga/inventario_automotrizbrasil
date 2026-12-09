import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/producto.dart';

class InventarioService {
  String get _urlBase => dotenv.env['SUPABASE_URL']!;
  String get _anonKey => dotenv.env['SUPABASE_ANON_KEY']!;
  // Token del usuario con sesión: las reglas de Supabase solo dejan pasar a usuarios logueados.
  String get _token =>
      Supabase.instance.client.auth.currentSession?.accessToken ?? _anonKey;

  Map<String, String> get _headersJson => {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_token',
        'Content-Type': 'application/json',
        'Prefer': 'return=representation',
      };

  // patrones: filtros de models/filtros.dart, se cumplen todos a la vez.
  Future<List<Producto>> buscarProductos(String query,
      {List<String> patrones = const []}) async {
    final textoBusqueda = query.trim();

    final params = <String, String>{
      'select': 'codigo,nombre,stock,precio_1,precio_3,descripcion,imagen_url',
      'order': 'nombre.asc',
      'limit': '200',
    };
    final condiciones = [
      for (final r in patrones) 'nombre.imatch."$r"',
    ];

    if (textoBusqueda.isNotEmpty) {
      final terminos = textoBusqueda
          .split(RegExp(r'\s+'))
          .where((termino) => termino.isNotEmpty)
          .toList();

      if (terminos.length == 1) {
        final termino = terminos.first;
        params['or'] = '(nombre.ilike.*$termino*,codigo.ilike.*$termino*)';
      } else {
        condiciones.addAll(terminos.map((termino) => 'nombre.ilike.*$termino*'));
      }
    }
    if (condiciones.isNotEmpty) params['and'] = '(${condiciones.join(',')})';

    final uri = Uri.parse('$_urlBase/rest/v1/productos')
        .replace(queryParameters: params);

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
    final rutaArchivo = '$codigo.jpg';
    final uri = Uri.parse('$_urlBase/storage/v1/object/productos/$rutaArchivo');

    final res = await http.post(
      uri,
      headers: {
        'apikey': _anonKey,
        'Authorization': 'Bearer $_token',
        'Content-Type': 'image/jpeg',
        'x-upsert': 'true',
      },
      body: bytes,
    );

    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception('Error al subir imagen (${res.statusCode}): ${res.body}');
    }

    final version = DateTime.now().millisecondsSinceEpoch;
    return '$_urlBase/storage/v1/object/public/productos/$rutaArchivo?v=$version';
  }

  Future<Producto> actualizarDetalleProducto({
    required Producto productoActual,
    String? nuevaDescripcion,
    String? nuevaImagenUrl,
  }) async {
    final descLimpia = nuevaDescripcion?.trim();
    final valorDesc =
        (descLimpia != null && descLimpia.isNotEmpty) ? descLimpia : null;
    final valorImg = nuevaImagenUrl ?? productoActual.imagenUrl;

    final uri = Uri.parse(
      '$_urlBase/rest/v1/productos?codigo=eq.${Uri.encodeComponent(productoActual.codigo)}',
    );

    final res = await http.patch(
      uri,
      headers: _headersJson,
      body: jsonEncode({
        'descripcion': valorDesc,
        'imagen_url': valorImg,
      }),
    );

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Error al guardar (${res.statusCode}): ${res.body}');
    }

    return productoActual.copyWith(
      descripcion: valorDesc,
      imagenUrl: valorImg,
      limpiarDescripcion: valorDesc == null,
    );
  }
}
