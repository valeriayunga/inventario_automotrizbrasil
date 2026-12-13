import { useEffect, useRef, useState } from 'react'
import { buscarClientes, clientes } from './carrito'
import { supabase } from './supabase'
import Cargando from './Cargando'

// Botón que abre una ventana para buscar el cliente (por nombre, apodo o cédula) y verlo en tarjetas.
// Al cliente elegido se le puede poner o cambiar el apodo (supabase/contactos.sql).
export default function ElegirCliente({ valor, alElegir }) {
  const ref = useRef()
  const [lista, setLista] = useState(null)
  const [error, setError] = useState(null)
  const [q, setQ] = useState('')
  const [apodo, setApodo] = useState(null) // texto mientras se edita el apodo; null = no se está editando

  useEffect(() => { clientes(supabase).then(setLista, e => setError(e.message)) }, [])

  function abrir() { setQ(''); ref.current.showModal() }
  function elegir(c) { setApodo(null); alElegir(c); ref.current.close() }

  async function guardarApodo(e) {
    e.preventDefault()
    const nuevo = apodo.trim() || null
    const { error } = await supabase.from('clientes').update({ apodo: nuevo }).eq('codigo', valor.codigo)
    if (error) return setError(error.message)
    setLista(l => l.map(c => c.codigo === valor.codigo ? { ...c, apodo: nuevo } : c))
    alElegir({ ...valor, apodo: nuevo })
    setApodo(null)
  }

  const t = q.trim()
  const vistos = buscarClientes(lista ?? [], t)

  return (
    <>
      {valor
        ? <div className="cliente-elegido">
            <Tarjeta c={valor} />
            {apodo === null
              ? <button type="button" onClick={() => setApodo(valor.apodo ?? '')}>✏️ Apodo</button>
              : <span className="editar-apodo">
                  <input value={apodo} onChange={e => setApodo(e.target.value)} placeholder="Ej: Don Lucho" autoFocus maxLength={40}
                    onKeyDown={e => e.key === 'Enter' && guardarApodo(e)} aria-label="Apodo del cliente" />
                  <button type="button" onClick={guardarApodo}>Guardar</button>
                </span>}
            <button type="button" onClick={abrir}>Cambiar</button>
          </div>
        : <button type="button" className="elegir-cliente" onClick={abrir}>👤 Elegir cliente</button>}

      <dialog ref={ref} className="clientes" onClick={e => e.target === ref.current && ref.current.close()}>
        <div className="clientes-contenido">
          <header>
            <h2>👤 Elegir cliente</h2>
            <button type="button" className="cerrar" onClick={() => ref.current.close()} aria-label="Cerrar">✕</button>
          </header>
          <input type="search" autoFocus placeholder="Escribe el nombre, apodo o cédula…" value={q} onChange={e => setQ(e.target.value)} />
          <div className="clientes-lista">
            {error && <p className="nota error">No se pudo cargar los clientes: {error}</p>}
            {!error && !lista && <Cargando texto="Cargando clientes…" />}
            {lista && !t && <p className="nota">Escribe el nombre, el apodo o la cédula.</p>}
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
      <b>{c.nombre}{c.apodo && <em className="apodo"> “{c.apodo}”</em>}</b>
      <span className="cliente-datos">
        {c.ruc && <span>🪪 {c.ruc}</span>}
        {c.ciudad && <span>📍 {c.ciudad}</span>}
        {c.telefono && <span>📞 {c.telefono}</span>}
      </span>
    </span>
  )
}
