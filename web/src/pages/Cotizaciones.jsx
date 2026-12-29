import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { agregarItem, apodos, conDescuento, dinero, tieneDescuento, totalItems } from '../carrito'
import { NombreCliente } from '../ElegirCliente'
import VerCatalogo from '../VerCatalogo'
import DocumentoCotizacion from '../DocumentoCotizacion'
import { enlaceWhatsapp } from '../tienda'
import Cargando from '../Cargando'
import Pedido from '../Pedido'

const fecha = f => new Date(f).toLocaleDateString('es', { day: 'numeric', month: 'short', year: 'numeric' })

// Cotizaciones (supabase/cotizaciones.sql): se arman en el carrito del Catálogo y aquí se ven por cliente.
// Se puede cambiar la cantidad, el descuento, quitar repuestos o agregar más desde el catálogo.
// El precio es siempre el del producto (precio 1, o precio 3 con descuento).
export default function Cotizaciones() {
  const [lista, setLista] = useState(null)
  const [apodo, setApodo] = useState({}) // { nombre: apodo }
  const [nueva, setNueva] = useState(false) // ventana "Nueva cotización" abierta
  const [error, setError] = useState(null)
  const [precios, setPrecios] = useState({}) // precios actuales de los productos, para el descuento
  const [documento, setDocumento] = useState(null) // { c, cliente } abierto como PDF

  async function cargar() {
    const { data, error } = await supabase.from('cotizaciones').select('*').order('fecha', { ascending: false })
    if (error) return setError(error.message)
    setLista(data)
    apodos(supabase, [...new Set(data.map(c => c.cliente))]).then(setApodo)
    const codigos = [...new Set(data.flatMap(c => c.items.map(i => i.codigo)))]
    if (!codigos.length) return
    const p = await supabase.from('productos').select('codigo,precio_1,precio_3,precio_calculado').in('codigo', codigos)
    setPrecios(Object.fromEntries((p.data ?? []).map(x => [x.codigo, x])))
  }
  useEffect(() => { cargar() }, [])

  // Datos del cliente (cédula, ciudad, teléfono) de la tabla clientes, por su nombre.
  async function datosCliente(nombre) {
    const { data } = await supabase.from('clientes').select('ruc,ciudad,telefono').eq('nombre', nombre).limit(1)
    return data?.[0] ?? null
  }

  async function verPdf(c) {
    setDocumento({ c, cliente: await datosCliente(c.cliente) })
  }

  async function whatsapp(c) {
    const cli = await datosCliente(c.cliente)
    const texto = `Hola ${c.cliente}, le saluda Automotriz Brasil. Le envío su cotización N° ${c.id} por ${dinero(c.total)}.`
    window.open(enlaceWhatsapp(cli?.telefono, texto), '_blank', 'noopener')
  }

  // Guarda la cotización armada en la ventana "Nueva cotización" (precios del producto, nunca editables).
  async function crear(cuando, cliente, items) {
    const { error } = await supabase.from('cotizaciones').insert({ ...cuando, cliente: cliente.nombre, items, total: totalItems(items) })
    if (error) return error.message
    setNueva(false)
    cargar()
    return null
  }

  async function borrar(c) {
    if (!confirm(`¿Borrar la cotización de ${c.cliente} del ${fecha(c.fecha)} (${dinero(c.total)})?`)) return
    const { error } = await supabase.from('cotizaciones').delete().eq('id', c.id)
    if (error) return setError(error.message)
    cargar()
  }

  // Guarda los repuestos nuevos de una cotización (y su total) y la actualiza en la lista.
  async function cambiarItems(c, items) {
    const { data, error } = await supabase.from('cotizaciones').update({ items, total: totalItems(items) }).eq('id', c.id).select().single()
    if (error) return setError(error.message)
    setLista(l => l.map(x => x.id === c.id ? data : x))
  }

  if (!lista) return error ? <p className="error">Error: {error}</p> : <Cargando />

  const porCliente = {} // Object.groupBy no existe en navegadores algo viejos
  for (const c of lista) (porCliente[c.cliente] ??= []).push(c)

  return (
    <>
      <h2>Cotizaciones</h2>
      {error && <p className="error">Error: {error}</p>}
      {nueva
        ? <div className="nuevo-fiado-abierto">
            <button className="cerrar-nuevo" onClick={() => setNueva(false)}>✕ Cerrar</button>
            <Pedido titulo="🧾 Nueva cotización" boton="Guardar cotización" textoAgregar="Agregar a la cotización" guardar={crear} />
          </div>
        : <button className="ver-catalogo abrir-nuevo" onClick={() => setNueva(true)}>🧾 Nueva cotización</button>}
      {lista.length === 0 && <p className="aviso">Todavía no hay cotizaciones. Arma el carrito en el Catálogo y toca “Guardar cotización”.</p>}
      {Object.entries(porCliente).map(([cliente, cots]) => (
        <details key={cliente} className="tabla">
          <summary className="deudor">
            <NombreCliente nombre={cliente} apodo={apodo[cliente]} />
            <small>{cots.length} {cots.length === 1 ? 'cotización' : 'cotizaciones'} · última {fecha(cots[0].fecha)}</small>
          </summary>
          {cots.map(c => (
            <div key={c.id} className="cotizacion">
              <header>
                <b>{fecha(c.fecha)}</b>
                <span>{c.items.length} repuestos</span>
                <b>{dinero(c.total)}</b>
                <VerCatalogo texto="➕ Agregar repuestos" textoAgregar={`Agregar a la cotización de ${c.cliente}`}
                  alAgregar={(p, descuento) => {
                    setPrecios(ps => ({ ...ps, [p.codigo]: p }))
                    cambiarItems(c, agregarItem(c.items, p, descuento))
                  }} />
                <button className="ver-catalogo" onClick={() => verPdf(c)}>📄 Ver PDF</button>
                <button className="ver-catalogo whatsapp" onClick={() => whatsapp(c)}>💬 WhatsApp</button>
                <button className="borrar" onClick={() => borrar(c)}>Borrar</button>
              </header>
              <div className="scroll"><table>
                <thead><tr><th>Código</th><th>Repuesto</th><th>Cant.</th><th>Descuento</th><th>Precio</th><th>Subtotal</th><th></th></tr></thead>
                <tbody>
                  {c.items.map(i => (
                    <tr key={i.codigo}><td>{i.codigo}</td><td>{i.nombre}</td>
                      <td><span className="cantidad">
                        <button aria-label="Uno menos" disabled={i.cant <= 1} onClick={() => cambiarItems(c, c.items.map(x => x === i ? { ...x, cant: x.cant - 1 } : x))}>−</button>
                        <b>{i.cant}</b>
                        <button aria-label="Uno más" onClick={() => cambiarItems(c, c.items.map(x => x === i ? { ...x, cant: x.cant + 1 } : x))}>+</button>
                      </span></td>
                      <td>{precios[i.codigo] && tieneDescuento(precios[i.codigo])
                        ? <label className={`cl-checkbox ${i.descuento ? 'si' : 'no'}`}><input type="checkbox" checked={Boolean(i.descuento)}
                            onChange={e => cambiarItems(c, c.items.map(x => x === i ? conDescuento(x, precios[i.codigo], e.target.checked) : x))} />
                            <span>{i.descuento ? 'Sí' : 'No'}</span></label>
                        : <small>—</small>}</td>
                      <td>{dinero(i.precio)}{(i.calculado || precios[i.codigo]?.precio_calculado) && <span className="calculado" title="Sin precio en el sistema: costo + IVA 15% ÷ 0.85">calculado</span>}</td><td><b>{dinero(i.precio * i.cant)}</b></td>
                      <td>{c.items.length > 1 && (
                        <button className="quitar" aria-label={`Quitar ${i.codigo}`} title="Quitar de la cotización"
                          onClick={() => confirm(`¿Quitar ${i.nombre} de la cotización?`) && cambiarItems(c, c.items.filter(x => x.codigo !== i.codigo))}>✕</button>
                      )}</td></tr>
                  ))}
                </tbody>
              </table></div>
            </div>
          ))}
        </details>
      ))}
      {documento && <DocumentoCotizacion c={documento.c} cliente={documento.cliente} onCerrar={() => setDocumento(null)} />}
    </>
  )
}
