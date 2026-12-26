from facturas_sri import leer

# Factura inventada (sin datos reales): 2 líneas del mismo repuesto, pago mitad efectivo.
XML = """<?xml version="1.0" encoding="UTF-8"?>
<factura id="comprobante" version="1.1.0">
  <infoTributaria><estab>001</estab><ptoEmi>001</ptoEmi><secuencial>000000123</secuencial></infoTributaria>
  <infoFactura>
    <fechaEmision>21/12/2026</fechaEmision>
    <importeTotal>34.50</importeTotal>
    <pagos>
      <pago><formaPago>01</formaPago><total>20.00</total></pago>
      <pago><formaPago>20</formaPago><total>14.50</total></pago>
    </pagos>
  </infoFactura>
  <detalles>
    <detalle><codigoPrincipal>02500 </codigoPrincipal><cantidad>1.0000</cantidad><precioTotalSinImpuesto>10.00</precioTotalSinImpuesto>
      <impuestos><impuesto><valor>1.50</valor></impuesto></impuestos></detalle>
    <detalle><codigoPrincipal>02500</codigoPrincipal><cantidad>1.0000</cantidad><precioTotalSinImpuesto>10.00</precioTotalSinImpuesto>
      <impuestos><impuesto><valor>1.50</valor></impuesto></impuestos></detalle>
    <detalle><codigoPrincipal>01467</codigoPrincipal><cantidad>1.0000</cantidad><precioTotalSinImpuesto>10.00</precioTotalSinImpuesto>
      <impuestos><impuesto><valor>1.50</valor></impuesto></impuestos></detalle>
  </detalles>
</factura>"""


def test_leer():
    factura, ventas = leer("clave", XML)
    assert factura == {"clave": "clave", "numero": "001-001-000000123", "fecha": "2026-12-21", "total": 34.5, "efectivo": 20.0}
    por = {v["codigo"]: v for v in ventas}
    assert por["02500"]["cantidad"] == 2 and por["02500"]["precio"] == 11.5
    assert por["01467"]["cantidad"] == 1 and por["01467"]["origen"] == "factura" and por["01467"]["fecha"] == "2026-12-21T12:00:00-05:00"
