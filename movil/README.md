# inventario_app

Facilitar la consulta rápida de existencias (stock), precios (precio_1 y precio_3) y códigos de repuestos en mostrador o almacén, permitiendo además documentar cada ítem con notas de aplicación/ubicación y fotografías.

## Arquitectura y conexión

Cliente Flutter estructurado en modelo (Producto), servicio (InventarioService) y vistas (ConsultaInventarioPage, DetalleProductoPage, EscanerPage), comunicándose mediante peticiones HTTP con flutter_dotenv y Supabase REST / Storage.

## Funciones implementadas
* Búsqueda por código o múltiples palabras clave separadas por espacios (RegExp + ilike).
* Escaneo de códigos de barras mediante mobile_scanner con control de linterna y prevención de lecturas duplicadas.
* Edición de descripcion e imagen_url en PostgreSQL y subida de imágenes redimensionadas/comprimidas al bucket productos de Supabase Storage.
