import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { buscarClientes, clientes, dinero } from '../carrito'
import { EditarApodo, Tarjeta } from '../ElegirCliente'
import { enlaceWhatsapp } from '../tienda'
import { Kpi } from './Dashboard.jsx'
import Cargando from '../Cargando'
import EtiquetaEnvio from '../EtiquetaEnvio'
import SinResultados from '../SinResultados'

// Clientes y proveedores del sistema (supabase/contactos.sql) con lo que importa en la tienda: cuánto
// deben, sus cotizaciones, su apodo, WhatsApp y la etiqueta de envío (a un proveedor, para devolver
// repuestos). Un solo buscador para los dos; los botones de arriba dejan solo unos u otros.
// Sin buscar, se ven unos pocos clientes de fuera de Loja (a los que se les envía) o todos los proveedores.
// shortcut: no hay compras por cliente (las ventas salen del stock, sin cliente); cuando se carguen facturas, ordenar por lo comprado.
const MAX_SIN_BUSCAR = 6

export default function Clientes() {
  const [lista, setLista] = useState(null)
  const [deben, setDeben] = useState({}) // { nombre: debe }
  const [cots, setCots] = useState({}) // { nombre: { n, ultima } }
  const [q, setQ] = useState('')
  const [error, setError] = useState(null)
  const [envio, setEnvio] = useState(null) // cliente o proveedor de la etiqueta de envío abierta
  const [proveedores, setProveedores] = useState([])
  const [ver, setVer] = useState('todos') // todos | clientes | proveedores

  useEffect(() => {
    clientes(supabase).then(setLista, e => setError(e.message))
    supabase.from('proveedores').select('codigo,nombre,ruc,ciudad,telefono,email,direccion').order('nombre')
      .then(({ data, error }) => error ? setError(error.message) : setProveedores(data.map(p => ({ ...p, proveedor: true }))))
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
  const activos = lista.filter(fuera).sort((a, b) => a.ciudad.localeCompare(b.ciudad) || a.nombre.localeCompare(b.nombre))
  const donde = ver === 'clientes' ? lista : ver === 'proveedores' ? proveedores : [...lista, ...proveedores]
  const vistos = q.trim() ? buscarClientes(donde, q, 60) : ver === 'proveedores' ? proveedores : activos.slice(0, MAX_SIN_BUSCAR)
  const cambiarApodo = (c, apodo) => setLista(l => l.map(x => x.codigo === c.codigo ? { ...x, apodo } : x))

  return (
    <>
      <h2>Clientes y proveedores</h2>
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
        placeholder="Buscar por nombre, apodo, cédula o RUC…" aria-label="Buscar cliente o proveedor" />
      <div className="dash-periodo ver-contactos" role="group" aria-label="Qué ver">
        {[['todos', 'Todos'], ['clientes', '👤 Clientes'], ['proveedores', '🚚 Proveedores']].map(([k, t]) => (
          <button key={k} className={ver === k ? 'activo' : ''} aria-pressed={ver === k} onClick={() => setVer(k)}>{t}</button>
        ))}
      </div>
      {vistos.length === 0 && (q.trim()
        ? <SinResultados titulo="¡No se encontró!" ayuda={`No hay ${ver === 'todos' ? 'clientes ni proveedores' : ver} con “${q}”. Revisa cómo lo escribiste.`} />
        : <p className="aviso">No hay clientes de fuera de Loja.</p>)}
      <div className="clientes-grid">
        {vistos.map(c => {
          const debe = !c.proveedor && deben[c.nombre]
          const cot = !c.proveedor && cots[c.nombre]
          return (
            <article key={(c.proveedor ? 'p' : 'c') + c.codigo} className={c.proveedor ? 'cliente-card es-proveedor' : 'cliente-card'}>
              <span className={c.proveedor ? 'tipo-contacto proveedor' : 'tipo-contacto'}>{c.proveedor ? '🚚 Proveedor' : '👤 Cliente'}</span>
              <Tarjeta c={c} />
              {(c.email || c.direccion) && (
                <span className="cliente-datos">
                  {c.email && <span>✉️ {c.email}</span>}
                  {c.direccion && <span>🏠 {c.direccion}</span>}
                </span>
              )}
              {!c.proveedor && <div className="cliente-estado">
                {debe ? <span className="debe">💵 Debe {dinero(debe)}</span> : <span className="al-dia">✓ No debe</span>}
                {cot && <span>🧾 {cot.n} {cot.n === 1 ? 'cotización' : 'cotizaciones'} · última {new Date(cot.ultima).toLocaleDateString('es')}</span>}
              </div>}
              <div className="cliente-acciones">
                {!c.proveedor && <EditarApodo cliente={c} alGuardar={apodo => cambiarApodo(c, apodo)} />}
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
