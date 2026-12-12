import { useEffect } from 'react'
import { createPortal } from 'react-dom'
import { dinero } from './carrito'
import { TIENDA } from './tienda'

const fechaLarga = f => new Date(f).toLocaleDateString('es', { day: 'numeric', month: 'long', year: 'numeric' })

// Cotización lista para el cliente. "Guardar como PDF" usa la impresión del navegador:
// al imprimir solo sale esta hoja (ver @media print en index.css).
export default function DocumentoCotizacion({ c, cliente, onCerrar }) {
  // El título de la pestaña es el nombre que el navegador propone para el PDF.
  useEffect(() => {
    const antes = document.title
    document.title = `Cotizacion ${c.id} - ${c.cliente}`
    return () => { document.title = antes }
  }, [c])

  return createPortal(
    <div className="documento-fondo">
      <div className="documento-barra">
        <button className="mas" onClick={() => window.print()}>📄 Guardar como PDF</button>
        <span>En la ventana que se abre, elige <b>“Guardar como PDF”</b> como impresora.</span>
        <button className="cerrar" onClick={onCerrar} aria-label="Cerrar">✕</button>
      </div>

      <article className="documento">
        <header>
          <div>
            <h1>{TIENDA.nombre}</h1>
            <p>Repuestos automotrices</p>
            {[TIENDA.direccion, TIENDA.ciudad].filter(Boolean).length > 0 && <p>{[TIENDA.direccion, TIENDA.ciudad].filter(Boolean).join(' · ')}</p>}
            {TIENDA.telefono && <p>Tel. {TIENDA.telefono}</p>}
            {TIENDA.ruc && <p>RUC {TIENDA.ruc}</p>}
          </div>
          <div className="documento-titulo">
            <h2>COTIZACIÓN</h2>
            <p>N° {c.id}</p>
            <p>{fechaLarga(c.fecha)}</p>
          </div>
        </header>

        <section className="documento-cliente">
          <small>Cliente</small>
          <b>{c.cliente}</b>
          <span>
            {[cliente?.ruc && `Cédula/RUC ${cliente.ruc}`, cliente?.ciudad, cliente?.telefono && `Tel. ${cliente.telefono}`].filter(Boolean).join(' · ')}
          </span>
        </section>

        <table>
          <thead><tr><th>Código</th><th>Repuesto</th><th>Cant.</th><th>Precio</th><th>Subtotal</th></tr></thead>
          <tbody>
            {c.items.map(i => (
              <tr key={i.codigo}>
                <td>{i.codigo}</td>
                <td>{i.nombre}{i.descuento && <em> desc.</em>}</td>
                <td>{i.cant}</td>
                <td>{dinero(i.precio)}</td>
                <td>{dinero(i.precio * i.cant)}</td>
              </tr>
            ))}
          </tbody>
        </table>

        <div className="documento-total">
          <span>TOTAL</span>
          <b>{dinero(c.total)}</b>
        </div>

        <footer>Este documento es una cotización, no es una factura. ¡Gracias por preferirnos!</footer>
      </article>
    </div>,
    document.body,
  )
}
