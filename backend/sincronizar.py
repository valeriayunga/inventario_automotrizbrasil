"""Lee los Excel que el papá deja en la carpeta de Drive y actualiza Supabase.

Uso:  python sincronizar.py            (carga lo que haya cambiado)
      python sincronizar.py --probar   (solo dice qué cargaría)
La carpeta va en .env: CARPETA_DRIVE=G:\\.shortcut-targets-by-id\\...\\INVENTARIO
De cada tipo (inventario, clientes, proveedores) carga solo el Excel más nuevo, y solo si
cambió desde la última vez (se anota en .sincronizado.json). Cargar uno viejo después de uno
nuevo haría bajar el stock y contaría ventas que no hubo.
"""
import json
import os
import subprocess
import sys
from datetime import datetime

import pandas as pd
from dotenv import load_dotenv

AQUI = os.path.dirname(os.path.abspath(__file__))
ESTADO = os.path.join(AQUI, ".sincronizado.json")
# Qué programa carga cada tipo; el tipo se reconoce por la primera columna del Excel.
CARGA = {"inventario": "pruebas.py", "clientes": "contactos.py", "proveedores": "contactos.py"}


def tipo(archivo):
    columnas = pd.read_excel(archivo, nrows=0).columns
    if "carticulo" in columnas:
        return "inventario"
    if "ccliente" in columnas:
        return "clientes"
    if "cproveedor" in columnas:
        return "proveedores"
    return None


def elegir(archivos, ya):
    """archivos: [(ruta, tipo, fecha)]; ya: {tipo: fecha ya cargada}. Devuelve {tipo: (ruta, fecha)} por cargar."""
    nuevos = {}
    for ruta, t, fecha in archivos:
        if t and fecha > nuevos.get(t, (None, 0))[1]:
            nuevos[t] = (ruta, fecha)
    return {t: v for t, v in nuevos.items() if v[1] > ya.get(t, 0)}


def main():
    load_dotenv(os.path.join(AQUI, ".env"))
    carpeta = os.getenv("CARPETA_DRIVE")
    assert carpeta and os.path.isdir(carpeta), f"No encuentro la carpeta de Drive: {carpeta!r} (¿Drive está abierto?)"
    ya = json.load(open(ESTADO)) if os.path.exists(ESTADO) else {}
    archivos = [(r, tipo(r), os.path.getmtime(r)) for n in os.listdir(carpeta)
                if n.lower().endswith((".xls", ".xlsx")) for r in [os.path.join(carpeta, n)]]
    por_cargar = elegir(archivos, ya)
    print(datetime.now().strftime("%Y-%m-%d %H:%M"), "-", ", ".join(f"{t}: {os.path.basename(r)}" for t, (r, _) in por_cargar.items()) or "nada nuevo")
    if "--probar" in sys.argv:
        return
    for t, (ruta, fecha) in por_cargar.items():
        subprocess.run([sys.executable, CARGA[t], ruta], cwd=AQUI, check=True)
        ya[t] = fecha
        json.dump(ya, open(ESTADO, "w"))  # se anota uno por uno: si el siguiente falla, este no se repite


if __name__ == "__main__":
    main()
