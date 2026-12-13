import { useEffect, useRef, useState } from 'react'
import { buscarClientes, clientes } from './carrito'
import { supabase } from './supabase'
import Cargando from './Cargando'

// Botón que abre una ventana para buscar el cliente (por nombre o cédula) y verlo en tarjetas.
export default function ElegirCliente({ valor, alElegir }) {
  const ref = useRef()
  const [lista, setLista] = useState(null)
  const [error, setError] = useState(null)
  const [q, setQ] = useState('')

  useEffect(() => { clientes(supabase).then(setLista, e => setError(e.message)) }, [])

  function abrir() { setQ(''); ref.current.showModal() }
  function elegir(c) { alElegir(c); ref.current.close() }

  const t = q.trim()
  const vistos = buscarClientes(lista ?? [], t)

  return (
    <>
      {valor
        ? <div className="cliente-elegido"><Tarjeta c={valor} /><button type="button" onClick={abrir}>Cambiar</button></div>
        : <button type="button" className="elegir-cliente" onClick={abrir}>👤 Elegir cliente</button>}

      <dialog ref={ref} className="clientes" onClick={e => e.target === ref.current && ref.current.close()}>
        <div className="clientes-contenido">
          <header>
            <h2>👤 Elegir cliente</h2>
            <button type="button" className="cerrar" onClick={() => ref.current.close()} aria-label="Cerrar">✕</button>
          </header>
          <input type="search" autoFocus placeholder="Escribe el nombre o la cédula…" value={q} onChange={e => setQ(e.target.value)} />
          <div className="clientes-lista">
            {error && <p className="nota error">No se pudo cargar los clientes: {error}</p>}
            {!error && !lista && <Cargando texto="Cargando clientes…" />}
            {lista && !t && <p className="nota">Escribe el nombre o la cédula.</p>}
            {lista && t && vistos.length === 0 && <p className="nota">No hay clientes con “{q}”.</p>}
            {vistos.map(c => (
              <button type="button" key={c.ruc ?? c.nombre} className="cliente-opcion" onClick={() => elegir(c)}><Tarjeta c={c} /></button>
            ))}
          </div>
        </div>
      </dialog>
    </>
  )
}

function Tarjeta({ c }) {
  return (
    <span className="cliente-tarjeta">
      <b>{c.nombre}</b>
      <span className="cliente-datos">
        {c.ruc && <span>🪪 {c.ruc}</span>}
        {c.ciudad && <span>📍 {c.ciudad}</span>}
        {c.telefono && <span>📞 {c.telefono}</span>}
      </span>
    </span>
  )
}
