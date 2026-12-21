"""Pone el stock mínimo de temporada de lluvias a los repuestos que más se gastan con la lluvia.

Así se activa "Qué hay que pedir" del Dashboard sin ir repuesto por repuesto.
Solo pone mínimo a los que no tienen uno (no pisa lo que el dueño puso a mano en la ficha).
Uso:  python minimos_lluvia.py           (pone los mínimos)
      python minimos_lluvia.py --quitar  (los vuelve a vacío, p. ej. cuando acaba la temporada)
"""
import re
import sys

import httpx
from dotenv import dotenv_values

# (cómo empieza el nombre, mínimo). Elegidos con la usuaria y su papá: lluvia = plumas, secador de aire, frenos.
GRUPOS = [
    (r"PLUMAS \d", 4),  # plumas (escobillas)
    (r"MOTOR PLUMAS", 2),
    (r"BARRA MECANISMO PLUMAS|PALANCA .*PLUMAS|PALANCA LIMPIAPARABRISAS", 1),
    (r"BOMBA LIMPIA", 2),  # bomba del agua del parabrisas
    (r"FILTRO SECADOR", 3),
    (r"VALVULA SECADOR|ACCES VALV SECADOR|VALVULA DRENAJE", 1),
    (r"PULMON FRENO", 2),
    (r"DIAFRAGMA PULMON", 3),
    (r"ACCES PULMON", 1),
    (r"RESORTE ZAPATA", 2),
    (r"TAMBOR (DELANTERO|POSTERIOR)", 1),
    (r"LIQUIDO FRENO", 3),
    (r"BOTELLA FRENO", 1),
]


def minimo(nombre):
    for patron, n in GRUPOS:
        if re.match(patron, nombre, re.I):
            return n
    return None


if __name__ == "__main__":
    v = dotenv_values(".env")
    url = v["SUPABASE_URL"] + "/rest/v1/productos"
    h = {"apikey": v["SUPABASE_KEY"], "Authorization": "Bearer " + v["SUPABASE_KEY"]}
    productos = []
    for desde in range(0, 100_000, 1000):
        lote = httpx.get(url, params={"select": "codigo,nombre,stock,stock_minimo", "order": "codigo",
                                      "offset": desde, "limit": 1000}, headers=h).json()
        productos += lote
        if len(lote) < 1000:
            break
    quitar = "--quitar" in sys.argv
    cambios = 0
    for p in productos:
        n = minimo(p["nombre"])
        if n is None or (not quitar and p["stock_minimo"]) or (quitar and p["stock_minimo"] != n):
            continue
        httpx.patch(url, params={"codigo": f"eq.{p['codigo']}"}, json={"stock_minimo": None if quitar else n},
                    headers=h).raise_for_status()
        cambios += 1
        print(f"{p['codigo']}  {'—' if quitar else n:>2}  stock {p['stock']:>3}  {p['nombre']}")
    print(f"{cambios} repuestos {'sin mínimo ahora' if quitar else 'con mínimo de lluvias'}.")
