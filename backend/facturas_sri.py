"""Carga las facturas del SRI: qué repuestos se vendieron y cuánto se pagó en efectivo.

Uso:  python facturas_sri.py
Lee los reportes .txt que se bajan de SRI en línea (Comprobantes electrónicos emitidos) y que
se guardan en la carpeta facturas_sri/ del proyecto. Con cada clave de acceso le pide el XML
al servicio público del SRI (no hace falta la clave del SRI), lo guarda en facturas_sri/xml/
(para no pedirlo dos veces) y sube a Supabase:
  - ventas: cada repuesto de la factura (origen 'factura'), para "lo más vendido".
  - facturas: número, fecha, total y efectivo, para "efectivo por depositar".
Los datos del cliente NO se suben (las facturas solo quedan en esta compu).
Antes hay que correr supabase/facturas.sql. Se puede correr varias veces: no duplica.
"""
import csv
import glob
import os
import time
import xml.etree.ElementTree as ET
from collections import defaultdict
from datetime import datetime

import httpx

AQUI = os.path.dirname(os.path.abspath(__file__))
CARPETA = os.path.join(AQUI, "..", "facturas_sri")
XMLS = os.path.join(CARPETA, "xml")
WS = "https://cel.sri.gob.ec/comprobantes-electronicos-ws/AutorizacionComprobantesOffline"
SOAP = ('<soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/" '
        'xmlns:ec="http://ec.gob.sri.ws.autorizacion"><soapenv:Body><ec:autorizacionComprobante>'
        '<claveAccesoComprobante>{}</claveAccesoComprobante></ec:autorizacionComprobante></soapenv:Body></soapenv:Envelope>')
EFECTIVO = "01"  # forma de pago del SRI: sin utilizar el sistema financiero


def claves():
    """Claves de acceso de las facturas de todos los reportes .txt."""
    out = set()
    for f in glob.glob(os.path.join(CARPETA, "*.txt")):
        with open(f, encoding="latin-1") as a:
            out |= {r["CLAVE_ACCESO"] for r in csv.DictReader(a, delimiter="\t")
                    if r.get("COMPROBANTE") == "Factura" and r.get("CLAVE_ACCESO")}
    return sorted(out)


def bajar(http, clave):
    """XML de la factura (el que firmó el emisor), del disco o del SRI. None si no está autorizada."""
    ruta = os.path.join(XMLS, clave + ".xml")
    if os.path.exists(ruta):
        with open(ruta, encoding="utf-8") as a:
            return a.read()
    r = http.post(WS, content=SOAP.format(clave), headers={"Content-Type": "text/xml;charset=UTF-8"})
    r.raise_for_status()
    raiz = ET.fromstring(r.content)
    estado = next((e.text for e in raiz.iter() if e.tag.endswith("estado")), None)
    comp = next((e.text for e in raiz.iter() if e.tag.endswith("comprobante")), None)
    if estado != "AUTORIZADO" or not comp:
        return None
    os.makedirs(XMLS, exist_ok=True)
    with open(ruta, "w", encoding="utf-8") as a:
        a.write(comp)
    time.sleep(0.3)  # sin apurar al SRI
    return comp


def leer(clave, xml):
    """De un XML de factura saca (fila de facturas, filas de ventas). Los repuestos repetidos se suman."""
    f = ET.fromstring(xml.encode("utf-8"))
    info = f.find("infoTributaria")
    fecha = datetime.strptime(f.findtext("infoFactura/fechaEmision"), "%d/%m/%Y").date().isoformat()
    numero = "-".join(info.findtext(t) for t in ("estab", "ptoEmi", "secuencial"))
    efectivo = sum(float(p.findtext("total")) for p in f.iterfind("infoFactura/pagos/pago")
                   if p.findtext("formaPago") == EFECTIVO)
    por_codigo = defaultdict(lambda: [0.0, 0.0])  # codigo: [cantidad, plata con IVA]
    for d in f.iterfind("detalles/detalle"):
        x = por_codigo[d.findtext("codigoPrincipal").strip()]
        x[0] += float(d.findtext("cantidad"))
        x[1] += float(d.findtext("precioTotalSinImpuesto")) + sum(float(i.findtext("valor")) for i in d.iterfind("impuestos/impuesto"))
    factura = {"clave": clave, "numero": numero, "fecha": fecha,
               "total": float(f.findtext("infoFactura/importeTotal")), "efectivo": round(efectivo, 2)}
    ventas = [{"factura": clave, "fecha": fecha, "codigo": c, "cantidad": round(n), "origen": "factura",
               "precio": round(plata / n, 2) if n else 0} for c, (n, plata) in por_codigo.items()]
    return factura, ventas


def main():
    from descripciones import supabase as s  # llave de servicio (backend/.env)
    todas = claves()
    ya = {r["clave"] for r in s.table("facturas").select("clave").in_("clave", todas).execute().data} if todas else set()
    nuevas = [c for c in todas if c not in ya]
    print(f"{len(todas)} facturas en los reportes, {len(nuevas)} nuevas.")
    facturas, ventas, malas = [], [], []
    with httpx.Client(timeout=30) as http:
        for i, c in enumerate(nuevas, 1):
            try:
                xml = bajar(http, c)
            except httpx.HTTPError as e:
                print(f"  No se pudo bajar {c[24:39]}: {e}")
                malas.append(c)
                continue
            if xml is None:
                malas.append(c)
                continue
            fa, ve = leer(c, xml)
            facturas.append(fa)
            ventas += ve
            if i % 20 == 0:
                print(f"  {i}/{len(nuevas)}")
    # primero las ventas: si algo falla, la factura no queda marcada como cargada y se reintenta
    if ventas:
        s.table("ventas").upsert(ventas, on_conflict="factura,codigo", ignore_duplicates=True).execute()
    if facturas:
        s.table("facturas").upsert(facturas, on_conflict="clave", ignore_duplicates=True).execute()
    print(f"Listo: {len(facturas)} facturas y {len(ventas)} repuestos vendidos subidos. "
          f"Efectivo en estas facturas: ${sum(f['efectivo'] for f in facturas):,.2f}")
    if malas:
        print(f"{len(malas)} no se pudieron bajar (se reintentan la próxima vez).")


if __name__ == "__main__":
    main()
