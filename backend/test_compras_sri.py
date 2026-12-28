from compras_sri import es_de_repuestos, leer

# Factura de proveedor inventada (sin datos reales): crédito a 30 días.
XML = """<factura><infoTributaria><ruc>0999999999001</ruc><razonSocial>PROVEEDOR DE PRUEBA</razonSocial>
<estab>001</estab><ptoEmi>002</ptoEmi><secuencial>000000045</secuencial></infoTributaria>
<infoFactura><fechaEmision>05/12/2026</fechaEmision><importeTotal>115.00</importeTotal>
<pagos><pago><formaPago>20</formaPago><total>115.00</total><plazo>30</plazo><unidadTiempo>DIAS</unidadTiempo></pago></pagos></infoFactura>
<detalles><detalle><codigoPrincipal> 55206C </codigoPrincipal><descripcion>RULIMAN RUEDA VW 17210</descripcion><cantidad>4</cantidad><precioTotalSinImpuesto>100.00</precioTotalSinImpuesto></detalle>
<detalle><codigoPrincipal>FLETE</codigoPrincipal><descripcion>FLETE</descripcion><cantidad>1</cantidad><precioTotalSinImpuesto>0</precioTotalSinImpuesto></detalle></detalles>
</factura>"""


def test_leer():
    pr, co, de = leer("clave", XML)
    assert pr == {"ruc": "0999999999001", "nombre": "PROVEEDOR DE PRUEBA"}
    assert co == {"clave": "clave", "ruc": "0999999999001", "fecha": "2026-12-05", "total": 115.0,
                  "numero": "001-002-000000045", "vence": "2027-01-04"}
    assert leer("c", XML.replace("<plazo>30</plazo>", "<plazo>0</plazo>"))[1]["vence"] is None  # contado
    assert de[0] == {"clave": "clave", "linea": 0, "codigo_proveedor": "55206C", "descripcion": "RULIMAN RUEDA VW 17210", "cantidad": 4.0, "costo": 25.0}
    assert es_de_repuestos([d["descripcion"] for d in de]) and not es_de_repuestos(["ATUN REAL 80GR", "PAN LARGO", "FLETE"]) and not es_de_repuestos([])
