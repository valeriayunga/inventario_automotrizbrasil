"""Carga las facturas de los proveedores: a quién se compró, cuánto y hasta cuándo hay que pagar.

Uso:  python compras_sri.py          (carga las facturas nuevas)
      python compras_sri.py --pdf    (vuelve a hacer y subir el PDF de todas)
Lee los reportes .txt de SRI en línea (Comprobantes electrónicos recibidos, se puede bajar el mes
entero) guardados en facturas_sri/. Con cada clave pide el XML al SRI igual que facturas_sri.py y sube:
  - proveedores_sri: RUC y nombre. Si es de repuestos se adivina por las palabras de lo que vende
    (supermercado, farmacia o banco no); la usuaria lo corrige en la página Proveedores. La lista del
    programa de facturación (tabla proveedores) no sirve: también tiene al banco y la farmacia.
  - compras: número, fecha, total y "vence" (fecha + plazo del crédito; vacío si fue de contado).
  - notas_credito: devoluciones (el proveedor resta esa plata de la factura que dice "numDocModificado").
  - compras_detalle: cada línea con el código del proveedor y el costo unitario sin IVA. Qué
    repuesto nuestro es cada código va en la tabla equivalencias (revisada una por una).
  - el PDF (sin nuestro logo) al lugar privado "facturas" de Storage.
Antes hay que correr supabase/compras.sql. Se puede correr varias veces: no duplica.
"""
import csv
import glob
import os
import re
import xml.etree.ElementTree as ET
from collections import defaultdict
from datetime import datetime, timedelta

import httpx

from facturas_sri import CARPETA, bajar, subir_pdf

REPUESTOS = re.compile(r"\b(VW|MB|MERCEDES|SCANIA|HINO|VOLKSWAGEN|AGRALE|OM ?\d{3}|OF ?\d{4}|1\d{3}|RULIMAN|PISTA|CAJA|EMBRAGUE|"
                       r"CARDAN|FRENO|MOTOR|BOCIN|RETEN|HOJAS?|PERNO|ARANDELA|EJE|BOMBA|EMPAQUE|RADIADOR|BANDA|FILTRO|"
                       r"VALVULA|CRUCETA|RESORTE|DISCO|ZAPATA|TAMBOR|SOPORTE)\b")


def claves():
    """{clave de acceso: fecha de autorización} de las facturas y notas de crédito de los reportes de recibidos."""
    out = {}
    for f in glob.glob(os.path.join(CARPETA, "*.txt")):
        with open(f, encoding="latin-1") as a:
            out |= {r["CLAVE_ACCESO"]: r.get("FECHA_AUTORIZACION", "") for r in csv.DictReader(a, delimiter="\t")
                    if r.get("TIPO_COMPROBANTE") in ("Factura", "Nota de Crédito") and r.get("CLAVE_ACCESO")}
    return out


def leer(clave, xml):
    """De un XML de proveedor saca (proveedor, compra, líneas de lo comprado)."""
    f = ET.fromstring(xml.encode("utf-8"))
    t = lambda ruta: (f.findtext(ruta) or "").strip()
    fecha = datetime.strptime(t("infoFactura/fechaEmision"), "%d/%m/%Y").date()
    # crédito: el plazo más largo en días (las facturas escriben "dias", "DIAS", "días"...)
    plazo = max((int(float(p.findtext("plazo") or 0)) for p in f.iterfind("infoFactura/pagos/pago")
                 if (p.findtext("unidadTiempo") or "").strip().lower() in ("dias", "días")), default=0)
    proveedor = {"ruc": t("infoTributaria/ruc"), "nombre": t("infoTributaria/razonSocial")}
    compra = {"clave": clave, "ruc": proveedor["ruc"], "fecha": fecha.isoformat(), "total": float(t("infoFactura/importeTotal")),
              "numero": "-".join(t(f"infoTributaria/{x}") for x in ("estab", "ptoEmi", "secuencial")),
              "vence": (fecha + timedelta(days=plazo)).isoformat() if plazo > 0 else None}
    detalle = []
    for i, d in enumerate(f.iterfind("detalles/detalle")):
        n = float(d.findtext("cantidad") or 0)
        detalle.append({"clave": clave, "linea": i, "codigo_proveedor": (d.findtext("codigoPrincipal") or "").strip(),
                        "descripcion": (d.findtext("descripcion") or "").strip(), "cantidad": n,
                        "costo": round(float(d.findtext("precioTotalSinImpuesto") or 0) / n, 4) if n else 0})
    return proveedor, compra, detalle


def leer_nota(clave, xml):
    """De una nota de crédito (devolución) saca (proveedor, nota)."""
    f = ET.fromstring(xml.encode("utf-8"))
    t = lambda ruta: (f.findtext(ruta) or "").strip()
    return ({"ruc": t("infoTributaria/ruc"), "nombre": t("infoTributaria/razonSocial")},
            {"clave": clave, "ruc": t("infoTributaria/ruc"), "numero": "-".join(t(f"infoTributaria/{x}") for x in ("estab", "ptoEmi", "secuencial")),
             "fecha": datetime.strptime(t("infoNotaCredito/fechaEmision"), "%d/%m/%Y").date().isoformat(),
             "total": float(t("infoNotaCredito/valorModificacion")), "factura": t("infoNotaCredito/numDocModificado"),
             "motivo": t("infoNotaCredito/motivo")})


def es_de_repuestos(descripciones):
    return sum(bool(REPUESTOS.search(d.upper())) for d in descripciones) >= 0.4 * len(descripciones) > 0


def main():
    import sys
    from descripciones import supabase as s  # llave de servicio (backend/.env)
    autorizadas = claves()
    if "--pdf" in sys.argv:
        from facturas_sri import XMLS
        hechas = [c for c in autorizadas if os.path.exists(os.path.join(XMLS, c + ".xml"))]
        for c in hechas:
            with open(os.path.join(XMLS, c + ".xml"), encoding="utf-8") as a:
                subir_pdf(s, c, a.read(), autorizadas[c], con_logo=False)
        print(f"Listo: {len(hechas)} PDF subidos.")
        return
    ya = set()  # las ya cargadas, de a 1000 (máximo de Supabase por pedido)
    while True:
        lote = s.table("compras").select("clave").order("clave").range(len(ya), len(ya) + 999).execute().data
        ya |= {r["clave"] for r in lote}
        if len(lote) < 1000:
            break
    ya |= {r["clave"] for r in s.table("notas_credito").select("clave").execute().data}  # shortcut: pocas, sin paginar hasta 1000
    nuevas = sorted(c for c in autorizadas if c not in ya)
    print(f"{len(autorizadas)} facturas de proveedores en los reportes, {len(nuevas)} nuevas.")
    proveedores, compras, detalle, notas, vende, malas = {}, [], [], [], defaultdict(list), 0
    with httpx.Client(timeout=30) as http:
        for c in nuevas:
            try:
                xml = bajar(http, c)
            except httpx.HTTPError as e:
                print(f"  No se pudo bajar {c[24:39]}: {e}")
                xml = None
            if xml is None:
                malas += 1
                continue
            if "<notaCredito" in xml[:300]:
                pr, nota = leer_nota(c, xml)
                subir_pdf(s, c, xml, autorizadas[c], con_logo=False)
                proveedores.setdefault(pr["ruc"], pr)
                notas.append(nota)
                continue
            pr, co, de = leer(c, xml)
            subir_pdf(s, c, xml, autorizadas[c], con_logo=False)
            proveedores[pr["ruc"]] = pr
            vende[pr["ruc"]] += [d["descripcion"] for d in de]
            compras.append(co)
            detalle += de
    # los proveedores ya guardados no se tocan: la usuaria pudo corregir si son de repuestos
    if proveedores:
        s.table("proveedores_sri").upsert([p | {"repuestos": es_de_repuestos(vende[r])} for r, p in proveedores.items()],
                                      on_conflict="ruc", ignore_duplicates=True).execute()
    # primero las líneas: si algo falla, la factura no queda como cargada y se reintenta
    if detalle:
        s.table("compras_detalle").upsert(detalle, on_conflict="clave,linea", ignore_duplicates=True).execute()
    if compras:
        s.table("compras").upsert(compras, on_conflict="clave", ignore_duplicates=True).execute()
    if notas:
        s.table("notas_credito").upsert(notas, on_conflict="clave", ignore_duplicates=True).execute()
    print(f"Listo: {len(compras)} facturas de {len(proveedores)} proveedores, ${sum(c['total'] for c in compras):,.2f}. "
          f"Notas de crédito: {len(notas)}, ${sum(n['total'] for n in notas):,.2f}.")
    if malas:
        print(f"{malas} no se pudieron bajar (se reintentan la próxima vez).")


if __name__ == "__main__":
    main()
