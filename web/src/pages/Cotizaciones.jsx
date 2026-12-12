import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { dinero, totalLineas } from '../carrito'
import Pedido from '../Pedido'

const fecha = f => new Date(f).toLocaleDateString('es', { day: 'numeric', month: 'short', year: 'numeric' })

// Cotizaciones (supabase/cotizaciones.sql): se arman aquí o desde el carrito, y se ven agrupadas por cliente.
export default function Cotizaciones() {
  const [lista, setLista] = useState(null)
  const [buscar, setBuscar] = useState('')
  const [error, setError] = useState(null)

  async function cargar() {
    const { data, error } = await supabase.from('cotizaciones').select('*').order('fecha', { ascending: false })
    if (error) return setError(error.message)
    setLista(data)
  }
  useEffect(() => { cargar() }, [])

  async function borrar(c) {
    if (!confirm(`¿Borrar la cotización de ${c.cliente} del ${fecha(c.fecha)} (${dinero(c.total)})?`)) return
    const { error } = await supabase.from('cotizaciones').delete().eq('id', c.id)
    if (error) return setError(error.message)
    cargar()
  }

  async function guardar(cuando, cliente, lineas) {
    const { error } = await supabase.from('cotizaciones').insert({
      ...cuando,
      cliente: cliente.nombre,
      items: lineas.map(l => ({ codigo: l.codigo, nombre: l.nombre, cant: l.cantidad, precio: l.precio })),
      total: Math.round(totalLineas(lineas) * 100) / 100,
    })
    if (error) return error.message
    cargar()
    return null
  }

  if (!lista) return error ? <p className="error">Error: {error}</p> : <p className="aviso">Cargando…</p>

  const q = buscar.trim().toLowerCase()
  const visibles = lista.filter(c => c.cliente.toLowerCase().includes(q))
  const porCliente = {} // Object.groupBy no existe en navegadores algo viejos
  for (const c of visibles) (porCliente[c.cliente] ??= []).push(c)

  return (
    <>
      <h2>Cotizaciones</h2>
      {error && <p className="error">Error: {error}</p>}
      <Pedido titulo="🧾 Nueva cotización" boton="Guardar cotización" guardar={guardar} />
      <input className="buscador" style={{ marginBottom: 16 }} type="search" placeholder="Buscar cliente…" value={buscar} onChange={e => setBuscar(e.target.value)} />
      {lista.length === 0 && <p className="aviso">Todavía no hay cotizaciones. Arma una arriba, o desde el carrito del Catálogo.</p>}
      {Object.entries(porCliente).map(([cliente, cots]) => (
        <details key={cliente} className="tabla">
          <summary className="deudor">
            <span>{cliente}</span>
            <small>{cots.length} {cots.length === 1 ? 'cotización' : 'cotizaciones'} · última {fecha(cots[0].fecha)}</small>
          </summary>
          {cots.map(c => (
            <div key={c.id} className="cotizacion">
              <header>
                <b>{fecha(c.fecha)}</b>
                <span>{c.items.length} repuestos</span>
                <b>{dinero(c.total)}</b>
                <button className="borrar" onClick={() => borrar(c)}>Borrar</button>
              </header>
              <div className="scroll"><table>
                <thead><tr><th>Código</th><th>Repuesto</th><th>Cant.</th><th>Precio</th><th>Subtotal</th></tr></thead>
                <tbody>
                  {c.items.map(i => (
                    <tr key={i.codigo}><td>{i.codigo}</td><td>{i.nombre}</td><td>{i.cant}</td><td>{dinero(i.precio)}</td><td><b>{dinero(i.precio * i.cant)}</b></td></tr>
                  ))}
                </tbody>
              </table></div>
            </div>
          ))}
        </details>
      ))}
    </>
  )
}
