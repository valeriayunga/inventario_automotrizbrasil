import os
import sys
from dotenv import load_dotenv
import re
import pandas as pd
from supabase import create_client

# 1. Conexión a Supabase
load_dotenv()
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_KEY")
supabase = create_client(SUPABASE_URL, SUPABASE_KEY)

def limpiar_texto(val):
    if pd.isna(val):
        return ""
    return re.sub(r"[\x00-\x1f\x7f-\x9f]", "", str(val)).strip()

# 2. Leer y filtrar el archivo sucio
# Uso: python pruebas.py inventario2.xls  (sin nombre usa inventario.xls). Sirve .xls o .xlsx.
archivo = sys.argv[1] if len(sys.argv) > 1 else "inventario.xls"
df = pd.read_excel(archivo, header=0, dtype={"carticulo": str, "cbarras": str})

columnas = {
    "carticulo": "codigo",
    "articulo": "nombre",
    "existencia": "stock",
    "promedio": "costo_promedio",
    "precioci1": "precio_1",
    "precioci3": "precio_3",
    "cbarras": "cbarras"
}
# Algunos Excel salen sin "promedio" (costo): entonces no se manda y queda el costo que ya estaba.
sin_costo = "promedio" not in df.columns
if sin_costo:
    del columnas["promedio"]
    print("Este Excel no trae costo promedio: se deja el que ya estaba.")
df_limpio = df[list(columnas.keys())].rename(columns=columnas)

# 3. Limpiar textos y números
df_limpio = df_limpio.dropna(subset=["codigo", "nombre"])
df_limpio["codigo"] = df_limpio["codigo"].apply(limpiar_texto)
df_limpio["nombre"] = df_limpio["nombre"].apply(limpiar_texto)
df_limpio["stock"] = df_limpio["stock"].fillna(0).astype(int)
if not sin_costo:
    df_limpio["costo_promedio"] = df_limpio["costo_promedio"].fillna(0.0).astype(float).round(4)
df_limpio["precio_1"] = df_limpio["precio_1"].fillna(0.0).astype(float).round(2)
df_limpio["precio_3"] = df_limpio["precio_3"].fillna(0.0).astype(float).round(2)
# Código de barras: vacío = None (algunos productos no tienen).
df_limpio["cbarras"] = df_limpio["cbarras"].apply(lambda v: limpiar_texto(v) or None)

# 4. Evitar códigos duplicados
df_limpio = df_limpio.groupby(["codigo"], as_index=False).agg(
    {c: ("sum" if c == "stock" else "first") for c in df_limpio.columns if c != "codigo"}
)

# Sin código de barras va None (pandas deja NaN, que no se puede mandar).
df_limpio["cbarras"] = df_limpio["cbarras"].astype(object).where(df_limpio["cbarras"].notna(), None)

# 5. Subir directo a Supabase en lotes de 500
registros = df_limpio.to_dict(orient="records")

for i in range(0, len(registros), 500):
    lote = registros[i:i + 500]
    supabase.table("productos").upsert(lote, on_conflict="codigo").execute()
    print(f"Subidos {min(i + 500, len(registros))} de {len(registros)}...")

print("¡Base de datos actualizada en Supabase!")