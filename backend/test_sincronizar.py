"""Prueba de sincronizar.elegir. Correr: python test_sincronizar.py"""
from sincronizar import elegir

archivos = [("inv_viejo.xls", "inventario", 10), ("inv_nuevo.xls", "inventario", 20),
            ("clientes.xls", "clientes", 15), ("otro.xls", None, 99)]
# Solo el inventario más nuevo; clientes ya estaba cargado con esa fecha; el desconocido no.
assert elegir(archivos, {"clientes": 15}) == {"inventario": ("inv_nuevo.xls", 20)}
# Nada nuevo si ya se cargó el más nuevo.
assert elegir(archivos, {"inventario": 20, "clientes": 15}) == {}
# Si el más nuevo ya estaba, no carga el viejo aunque nunca se cargó.
assert elegir([("a.xls", "inventario", 5)], {"inventario": 20}) == {}
print("ok")
