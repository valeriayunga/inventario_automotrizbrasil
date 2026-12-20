import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { buscarClientes, clientes, dinero } from '../carrito'
import { EditarApodo, Tarjeta } from '../ElegirCliente'
import { enlaceWhatsapp } from '../tienda'
import { Kpi } from './Dashboard.jsx'
import Cargando from '../Cargando'
import EtiquetaEnvio from '../EtiquetaEnvio'

// Clientes del sistema (supabase/contactos.sql) con lo que importa en la tienda: cuánto deben,
// sus cotizaciones, su apodo y un botón de WhatsApp. Sin buscar, se ven los que deben o tienen cotizaciones
// y los de fuera de Loja (a los que se les envía).
// shortcut: no hay compras por cliente (las ventas salen del stock, sin cliente); cuando se carguen facturas, ordenar por lo comprado.
const MAX_SIN_BUSCAR = 6

export default function Clientes() {
  const [lista, setLista] = useState(null)
  const [deben, setDeben] = useState({}) // { nombre: debe }
  const [cots, setCots] = useState({}) // { nombre: { n, ultima } }
  const [q, setQ] = useState('')
  const [error, setError] = useState(null)
  const [envio, setEnvio] = useState(null) // cliente de la etiqueta de envío abierta

  useEffect(() => {
    clientes(supabase).then(setLista, e => setError(e.message))
    supabase.from('deudas').select('cliente,debe').then(({ data }) =>
      setDeben(Object.fromEntries((data ?? []).map(d => [d.cliente, Number(d.debe)]))))
    supabase.from('cotizaciones').select('cliente,fecha').then(({ data }) => {
      const c = {}
      for (const x of data ?? []) {
        const v = (c[x.cliente] ??= { n: 0, ultima: x.fecha })
        v.n++
        if (x.fecha > v.ultima) v.ultima = x.fecha
      }
      setCots(c)
    })
  }, [])

  if (error) return <p className="error">Error: {error}</p>
  if (!lista) return <Cargando texto="Cargando clientes…" />

  const fuera = c => c.ciudad?.trim() && c.ciudad.trim().toUpperCase() !== 'LOJA'
  const activos = lista.filter(c => deben[c.nombre] || cots[c.nombre] || fuera(c))
    .sort((a, b) => (deben[b.nombre] ?? 0) - (deben[a.nombre] ?? 0) || (cots[b.nombre]?.n ?? 0) - (cots[a.nombre]?.n ?? 0)
      || (a.ciudad ?? '').localeCompare(b.ciudad ?? '') || a.nombre.localeCompare(b.nombre))
  const vistos = q.trim() ? buscarClientes(lista, q, 60) : activos.slice(0, MAX_SIN_BUSCAR)
  const cambiarApodo = (c, apodo) => setLista(l => l.map(x => x.codigo === c.codigo ? { ...x, apodo } : x))

  return (
    <>
      <h2>Clientes</h2>
      <details className="tabla">
        <summary>Resumen</summary>
        <div className="kpis" style={{ padding: 14, margin: 0 }}>
          <Kpi titulo="Clientes" valor={lista.length.toLocaleString('es')} />
          <Kpi titulo="Deben" valor={Object.keys(deben).length} tono="ambar" />
          <Kpi titulo="Con cotizaciones" valor={Object.keys(cots).length} />
          <Kpi titulo="Con apodo" valor={lista.filter(c => c.apodo).length} tono="verde" />
        </div>
      </details>
      <input className="buscador" style={{ marginBottom: 16 }} type="search" value={q} onChange={e => setQ(e.target.value)}
        placeholder="Buscar por nombre, apodo o cédula…" aria-label="Buscar cliente" />
      {!q.trim() && <p className="nota-clientes">Se muestran {MAX_SIN_BUSCAR} clientes: primero los que deben o tienen cotizaciones, después los de fuera de Loja. Busca para ver a cualquier otro.</p>}
      {vistos.length === 0 && <p className="aviso">{q.trim() ? `No hay clientes con “${q}”.` : 'Todavía nadie debe ni tiene cotizaciones.'}</p>}
      <div className="clientes-grid">
        {vistos.map(c => {
          const debe = deben[c.nombre]
          const cot = cots[c.nombre]
          return (
            <article key={c.codigo} className="cliente-card">
              <Tarjeta c={c} />
              {(c.email || c.direccion) && (
                <span className="cliente-datos">
                  {c.email && <span>✉️ {c.email}</span>}
                  {c.direccion && <span>🏠 {c.direccion}</span>}
                </span>
              )}
              <div className="cliente-estado">
                {debe ? <span className="debe">💵 Debe {dinero(debe)}</span> : <span className="al-dia">✓ No debe</span>}
                {cot && <span>🧾 {cot.n} {cot.n === 1 ? 'cotización' : 'cotizaciones'} · última {new Date(cot.ultima).toLocaleDateString('es')}</span>}
              </div>
              <div className="cliente-acciones">
                <EditarApodo cliente={c} alGuardar={apodo => cambiarApodo(c, apodo)} />
                <button className="ver-catalogo envio" onClick={() => setEnvio(c)}>📦 Etiqueta de envío</button>
                {c.telefono && (
                  <a className="ver-catalogo whatsapp" target="_blank" rel="noopener"
                    href={enlaceWhatsapp(c.telefono, `Hola ${c.apodo ?? c.nombre}, le saluda Automotriz Brasil.`)}>💬 WhatsApp</a>
                )}
              </div>
            </article>
          )
        })}
      </div>
      {envio && <EtiquetaEnvio cliente={envio} onCerrar={() => setEnvio(null)} />}
    </>
  )
}
