"""Sube clientes o proveedores desde el Excel del sistema a Supabase.

Uso:  python contactos.py clientes.xls
      python contactos.py provehedores.xls
Si el código ya existe, actualiza sus datos.
"""
import os
import re
import sys

import pandas as pd
from dotenv import load_dotenv
from supabase import create_client

load_dotenv()
supabase = create_client(os.getenv("SUPABASE_URL"), os.getenv("SUPABASE_KEY"))


def limpio(v):
    if pd.isna(v):
        return None
    return re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f\x7f-\x9f]", " ", str(v))).strip() or None


df = pd.read_excel(sys.argv[1], dtype=str)
if "ccliente" in df.columns:
    tabla, cod, nom = "clientes", "ccliente", "cliente"
else:
    tabla, cod, nom = "proveedores", "cproveedor", "proveedor"
df = df.rename(columns={cod: "codigo", nom: "nombre", "numeroide": "ruc", "direccion1": "direccion", "telefono1": "telefono"})
filas = [{k: limpio(v) for k, v in f.items()}
         for f in df[["codigo", "nombre", "ruc", "email", "telefono", "direccion", "ciudad"]].to_dict("records")]
filas = [f for f in filas if f["codigo"] and f["nombre"]]
for f in filas:  # el Excel mezcla "QUITO" y "Loja"
    f["ciudad"] = f["ciudad"] and f["ciudad"].title()
assert len({f["codigo"] for f in filas}) == len(filas), "hay códigos repetidos en el Excel"

for i in range(0, len(filas), 500):
    supabase.table(tabla).upsert(filas[i:i + 500], on_conflict="codigo").execute()
print(f"Subidos {len(filas)} {tabla}.")
