"""Ayuda a llenar descripciones de productos que no tienen.

Uso:  python descripciones.py pendientes 100           -> muestra "codigo|nombre" de los próximos 100 sin descripción
      python descripciones.py subir archivo.json      -> sube {"codigo": "descripción", ...} (con - lee de la entrada)

Nunca reemplaza una descripción que ya exista (por ejemplo, las escritas desde la app).
"""
import json
import os
import sys

from dotenv import load_dotenv
from supabase import create_client

load_dotenv()
supabase = create_client(os.getenv("SUPABASE_URL"), os.getenv("SUPABASE_KEY"))


def pendientes(cantidad):
    filas = (supabase.table("productos").select("codigo,nombre")
             .is_("descripcion", "null").order("codigo").limit(cantidad).execute().data)
    print("\n".join(f"{f['codigo']}|{f['nombre']}" for f in filas))


def subir(archivo):
    if archivo == "-":
        descripciones = json.load(sys.stdin)
    else:
        with open(archivo, encoding="utf-8") as f:
            descripciones = json.load(f)
    ok = 0
    for codigo, texto in descripciones.items():
        # is_ null: si alguien escribió una descripción mientras tanto, no se pisa.
        filas = (supabase.table("productos").update({"descripcion": texto.strip()})
                 .eq("codigo", codigo).is_("descripcion", "null").execute().data)
        ok += len(filas)
    print(f"Subidas {ok} de {len(descripciones)} descripciones.")


if __name__ == "__main__":
    {"pendientes": lambda: pendientes(int(sys.argv[2])),
     "subir": lambda: subir(sys.argv[2])}[sys.argv[1]]()
