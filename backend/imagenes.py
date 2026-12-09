"""Busca en internet una imagen para cada producto sin foto y la sube comprimida.

Uso:  python imagenes.py 20     (prueba con 20 productos)
      python imagenes.py        (todos los que no tienen foto)

Nunca reemplaza una foto que ya exista (por ejemplo, las que se toman desde la app).
"""
import io
import os
import re
import sys
import time

import httpx
from ddgs import DDGS
from dotenv import load_dotenv
from PIL import Image
from supabase import create_client

load_dotenv()
URL = os.getenv("SUPABASE_URL")
supabase = create_client(URL, os.getenv("SUPABASE_KEY"))
BUCKET = "productos"
LADO = 400  # píxeles del lado más largo
CALIDAD = 60  # calidad WebP: ~10-20 KB por imagen


def comprimir(datos):
    img = Image.open(io.BytesIO(datos))
    img.thumbnail((LADO, LADO))
    if img.mode not in ("RGB", "RGBA"):
        img = img.convert("RGBA" if "transparency" in img.info else "RGB")
    salida = io.BytesIO()
    img.save(salida, "WEBP", quality=CALIDAD, method=6)
    return salida.getvalue()


def buscar_imagen(ddgs, nombre):
    """Devuelve la primera imagen de los resultados que se pueda descargar y abrir."""
    for r in ddgs.images(nombre, region="es-es", max_results=6):
        try:
            resp = httpx.get(r["image"], timeout=10, follow_redirects=True,
                             headers={"User-Agent": "Mozilla/5.0"})
            resp.raise_for_status()
            return comprimir(resp.content)
        except Exception:
            continue  # imagen caída o formato raro: probar la siguiente
    return None


def sin_foto(limite):
    productos = []
    for desde in range(0, 100_000, 1000):
        lote = (supabase.table("productos").select("codigo,nombre")
                .is_("imagen_url", "null").order("codigo")
                .range(desde, desde + 999).execute().data)
        productos += lote
        if len(lote) < 1000 or (limite and len(productos) >= limite):
            break
    return productos[:limite] if limite else productos


def main():
    limite = int(sys.argv[1]) if len(sys.argv) > 1 else None
    productos = sin_foto(limite)
    print(f"Productos sin foto a procesar: {len(productos)}")
    ddgs = DDGS()
    ok = fallos = 0
    for n, p in enumerate(productos, 1):
        try:
            imagen = buscar_imagen(ddgs, p["nombre"])
        except Exception as e:  # DuckDuckGo limita si se le pregunta muy rápido
            print(f"  Pausa por límite de búsquedas ({e.__class__.__name__}), esperando 60 s...")
            time.sleep(60)
            imagen = None
        if imagen:
            ruta = "ref/" + re.sub(r"[^A-Za-z0-9_-]", "_", p["codigo"]) + ".webp"
            supabase.storage.from_(BUCKET).upload(
                ruta, imagen, {"content-type": "image/webp", "upsert": "true"})
            url = f"{URL}/storage/v1/object/public/{BUCKET}/{ruta}"
            # is_ null: si mientras tanto alguien subió una foto real, no se pisa.
            (supabase.table("productos").update({"imagen_url": url})
             .eq("codigo", p["codigo"]).is_("imagen_url", "null").execute())
            ok += 1
            print(f"[{n}/{len(productos)}] OK  {p['codigo']}  {len(imagen) // 1024} KB  {p['nombre'][:50]}")
        else:
            fallos += 1
            print(f"[{n}/{len(productos)}] --  {p['codigo']}  sin imagen  {p['nombre'][:50]}")
        time.sleep(2)  # ir despacio para que DuckDuckGo no bloquee
    print(f"\nListo: {ok} con imagen, {fallos} sin encontrar.")


if __name__ == "__main__":
    main()
