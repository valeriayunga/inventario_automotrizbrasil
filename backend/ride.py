"""Arma el PDF de una factura (RIDE) igual al formato del SRI, desde su XML autorizado."""
import io
import os
import xml.etree.ElementTree as ET

from reportlab.graphics.barcode import code128
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import Image, Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

LOGO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "logos", "automotriz-brasil.png")
PAGOS = {"01": "SIN UTILIZACION DEL SISTEMA FINANCIERO", "15": "COMPENSACIÓN DE DEUDAS", "16": "TARJETA DE DÉBITO",
         "17": "DINERO ELECTRÓNICO", "18": "TARJETA PREPAGO", "19": "TARJETA DE CRÉDITO",
         "20": "OTROS CON UTILIZACIÓN DEL SISTEMA FINANCIERO", "21": "ENDOSO DE TÍTULOS"}
CHICA = ParagraphStyle("chica", fontName="Helvetica", fontSize=7.5, leading=9.5)
NEGRA = ParagraphStyle("negra", parent=CHICA, fontName="Helvetica-Bold")
DER = ParagraphStyle("der", parent=CHICA, alignment=2)
TITULO = ParagraphStyle("titulo", parent=NEGRA, fontSize=13, leading=16)
CAJA = [("BOX", (0, 0), (-1, -1), 0.8, colors.black), ("VALIGN", (0, 0), (-1, -1), "TOP")]


def logo_chico():
    """El logo achicado (el original pesa mucho y cada PDF quedaría de casi 1 MB)."""
    from PIL import Image as Foto
    img = Foto.open(LOGO).convert("RGB")
    img.thumbnail((600, 600))
    b = io.BytesIO()
    img.save(b, "JPEG", quality=85)
    b.seek(0)
    return b


def plata(v):
    return f"{float(v or 0):,.2f}"


def ride(xml, fecha_autorizacion="", con_logo=True):
    f = ET.fromstring(xml.encode("utf-8"))
    t = lambda ruta, raiz=f: (raiz.findtext(ruta) or "").strip()
    P = lambda texto, estilo=CHICA: Paragraph(texto, estilo)
    clave = t("infoTributaria/claveAcceso")
    nc = f.tag == "notaCredito"  # devolución: mismo formato, con la factura que modifica y el motivo
    i = "infoNotaCredito" if nc else "infoFactura"

    # Arriba a la izquierda: logo y datos del emisor. A la derecha: RUC, número, autorización y clave.
    logo = Image(logo_chico(), width=70 * mm, height=28 * mm, kind="proportional") if con_logo and os.path.exists(LOGO) else P("NO TIENE LOGO", NEGRA)  # las de proveedores no llevan nuestro logo
    emisor = Table([[P(t("infoTributaria/razonSocial"), NEGRA)],
                    [P(t("infoTributaria/nombreComercial"))],
                    [P(f"<b>Dirección Matriz:</b> {t('infoTributaria/dirMatriz')}")],
                    [P(f"<b>Dirección Sucursal:</b> {t(f'{i}/dirEstablecimiento')}")],
                    [P(f"<b>OBLIGADO A LLEVAR CONTABILIDAD:</b> {t(f'{i}/obligadoContabilidad') or 'NO'}")]],
                   colWidths=[88 * mm], style=CAJA + [("TOPPADDING", (0, 0), (-1, -1), 2)])
    barras = code128.Code128(clave, barHeight=11 * mm, barWidth=0.21 * mm, humanReadable=False)
    derecha = Table([[P(f"<b>R.U.C.:</b> {t('infoTributaria/ruc')}", ParagraphStyle('r', parent=CHICA, fontSize=9))],
                     [P("NOTA DE CRÉDITO" if nc else "FACTURA", TITULO)],
                     [P(f"<b>No.</b> {t('infoTributaria/estab')}-{t('infoTributaria/ptoEmi')}-{t('infoTributaria/secuencial')}")],
                     [P("<b>NÚMERO DE AUTORIZACIÓN</b>")], [P(clave)],
                     [P(f"<b>FECHA Y HORA DE AUTORIZACIÓN:</b> {fecha_autorizacion}")],
                     [P(f"<b>AMBIENTE:</b> {'PRODUCCIÓN' if t('infoTributaria/ambiente') == '2' else 'PRUEBAS'}")],
                     [P(f"<b>EMISIÓN:</b> {'NORMAL' if t('infoTributaria/tipoEmision') == '1' else 'CONTINGENCIA'}")],
                     [P("<b>CLAVE DE ACCESO</b>")], [barras], [P(clave)]],
                    colWidths=[92 * mm], style=CAJA + [("TOPPADDING", (0, 0), (-1, -1), 1.5)])
    cabeza = Table([[Table([[logo], [Spacer(1, 3 * mm)], [emisor]], colWidths=[90 * mm]), derecha]],
                   colWidths=[94 * mm, 92 * mm], style=[("VALIGN", (0, 0), (-1, -1), "BOTTOM"), ("LEFTPADDING", (0, 0), (-1, -1), 0)])

    comprador = Table([[P(f"<b>Razón Social / Nombres y Apellidos:</b> {t(f'{i}/razonSocialComprador')}"),
                        P(f"<b>Identificación:</b> {t(f'{i}/identificacionComprador')}")],
                       [P(f"<b>Fecha Emisión:</b> {t(f'{i}/fechaEmision')}"), P("<b>Guía Remisión:</b>")],
                       [P(f"<b>Dirección:</b> {t(f'{i}/direccionComprador')}"), ""]]
                      + ([[P(f"<b>Comprobante que se modifica:</b> FACTURA {t(f'{i}/numDocModificado')} del {t(f'{i}/fechaEmisionDocSustento')}"),
                           P(f"<b>Razón:</b> {t(f'{i}/motivo')}")]] if nc else []),
                      colWidths=[120 * mm, 66 * mm], style=CAJA)

    filas = [[P(x, NEGRA) for x in ("Cod. Principal", "Cod. Auxiliar", "Cant.", "Descripción", "Precio Unitario", "Descuento", "Precio Total")]]
    for d in f.iterfind("detalles/detalle"):
        filas.append([P(t("codigoPrincipal", d) or t("codigoInterno", d)), P(t("codigoAuxiliar", d)), P(f"{float(t('cantidad', d) or 0):g}"), P(t("descripcion", d)),
                      P(f"{float(t('precioUnitario', d) or 0):,.4f}", DER), P(plata(t("descuento", d)), DER), P(plata(t("precioTotalSinImpuesto", d)), DER)])
    detalle = Table(filas, colWidths=[20 * mm, 22 * mm, 12 * mm, 74 * mm, 22 * mm, 16 * mm, 20 * mm], repeatRows=1,
                    style=[("GRID", (0, 0), (-1, -1), 0.6, colors.black), ("VALIGN", (0, 0), (-1, -1), "TOP"),
                           ("ALIGN", (2, 1), (2, -1), "CENTER"), ("ALIGN", (4, 1), (-1, -1), "RIGHT")])

    # Abajo: información adicional y forma de pago a la izquierda; totales a la derecha.
    base = {"0": 0.0, "iva": 0.0, "no": 0.0, "ex": 0.0}
    iva, tarifa = 0.0, "15"
    for x in f.iterfind(f"{i}/totalConImpuestos/totalImpuesto"):
        if t("codigo", x) != "2":
            continue
        cp = t("codigoPorcentaje", x)
        clase = {"0": "0", "6": "no", "7": "ex"}.get(cp, "iva")
        base[clase] += float(t("baseImponible", x) or 0)
        if clase == "iva":
            iva += float(t("valor", x) or 0)
            tarifa = {"2": "12", "3": "14", "4": "15", "5": "5", "8": "8", "10": "13"}.get(cp, tarifa)
    totales = Table([[P(n), P(plata(v), DER)] for n, v in [
        (f"SUBTOTAL {tarifa}%", base["iva"]), ("SUBTOTAL 0%", base["0"]), ("SUBTOTAL NO OBJETO DE IVA", base["no"]),
        ("SUBTOTAL EXENTO DE IVA", base["ex"]), ("SUBTOTAL SIN IMPUESTOS", t(f"{i}/totalSinImpuestos")),
        ("TOTAL DESCUENTO", t(f"{i}/totalDescuento")), ("ICE", 0), (f"IVA {tarifa}%", iva),
        ("PROPINA", t(f"{i}/propina")), ("<b>VALOR TOTAL</b>", t(f"{i}/importeTotal") or t(f"{i}/valorModificacion"))]],
        colWidths=[46 * mm, 22 * mm], style=[("GRID", (0, 0), (-1, -1), 0.6, colors.black), ("ALIGN", (1, 0), (1, -1), "RIGHT")])
    adicional = [[P("Información Adicional", NEGRA), ""]] + [
        [P(c.get("nombre", "")), P(c.text or "")] for c in f.iterfind("infoAdicional/campoAdicional")]
    info = Table(adicional, colWidths=[30 * mm, 80 * mm], style=CAJA + [("SPAN", (0, 0), (-1, 0))])
    pagos = Table([[P("Forma de pago", NEGRA), P("Plazo", NEGRA), P("Valor", NEGRA)]] + [
        [P(PAGOS.get(t("formaPago", p), t("formaPago", p))), P(f"{t('plazo', p)} {t('unidadTiempo', p).lower()}".strip()),
         P(plata(t("total", p)), DER)] for p in f.iterfind(f"{i}/pagos/pago")],
        colWidths=[62 * mm, 20 * mm, 28 * mm], style=[("GRID", (0, 0), (-1, -1), 0.6, colors.black), ("ALIGN", (2, 1), (2, -1), "RIGHT")])
    pie = Table([[Table([[info], [Spacer(1, 3 * mm)], [Spacer(1, 1) if nc else pagos]], colWidths=[112 * mm]), totales]],
                colWidths=[116 * mm, 70 * mm], style=[("VALIGN", (0, 0), (-1, -1), "TOP"), ("LEFTPADDING", (0, 0), (-1, -1), 0)])

    salida = io.BytesIO()
    SimpleDocTemplate(salida, pagesize=A4, leftMargin=12 * mm, rightMargin=12 * mm, topMargin=10 * mm, bottomMargin=10 * mm,
                      title=f"{'Nota de crédito' if nc else 'Factura'} {t('infoTributaria/secuencial')}").build(
        [cabeza, Spacer(1, 3 * mm), comprador, Spacer(1, 3 * mm), detalle, Spacer(1, 3 * mm), pie])
    return salida.getvalue()
