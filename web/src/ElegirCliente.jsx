import { useEffect, useRef, useState } from 'react'
import { buscarClientes, clientes } from './carrito'
import { supabase } from './supabase'
import Cargando from './Cargando'
import SinResultados from './SinResultados'

// Botón que abre una ventana para buscar el cliente (por nombre, apodo o cédula) y verlo en tarjetas.
// Al cliente elegido se le puede poner o cambiar el apodo (supabase/contactos.sql).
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
        ? <div className="cliente-elegido">
            <Tarjeta c={valor} />
            <EditarApodo cliente={valor} alGuardar={apodo => {
              setLista(l => l?.map(c => c.codigo === valor.codigo ? { ...c, apodo } : c))
              alElegir({ ...valor, apodo })
            }} />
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
            {lista && t && vistos.length === 0 && <SinResultados titulo="¡No se encontró ese cliente!" ayuda={`No hay clientes con “${q}”.`} />}
            {vistos.map(c => (
              <button type="button" key={c.ruc ?? c.nombre} className="cliente-opcion" onClick={() => elegir(c)}><Tarjeta c={c} /></button>
            ))}
          </div>
        </div>
      </dialog>
    </>
  )
}

// Datos del cliente: el apodo primero (si tiene), luego el nombre, cédula, ciudad y teléfono.
export function Tarjeta({ c }) {
  return (
    <span className="cliente-tarjeta">
      {c.apodo && <b className="apodo">{c.apodo}</b>}
      <b className={c.apodo ? 'nombre-sec' : ''}>{c.nombre}</b>
      <span className="cliente-datos">
        {c.ruc && <span>🪪 {c.ruc}</span>}
        {c.ciudad && <span>📍 {c.ciudad}</span>}
        {c.telefono && <span>📞 {c.telefono}</span>}
      </span>
    </span>
  )
}

// Nombre del cliente para títulos (Por cobrar, Cotizaciones): el apodo primero y el nombre más chico.
export const NombreCliente = ({ nombre, apodo }) => apodo
  ? <span className="nombre-cliente"><strong className="apodo">{apodo}</strong> <small>{nombre}</small></span>
  : <span className="nombre-cliente">{nombre}</span>

// Botón "✏️ Apodo" que se vuelve una casilla para escribirlo. Con sesión solo se puede cambiar el apodo.
export function EditarApodo({ cliente, alGuardar }) {
  const [texto, setTexto] = useState(null) // null = no se está editando
  const [error, setError] = useState(null)

  async function guardar(e) {
    e.preventDefault()
    const nuevo = texto.trim() || null
    const { error } = await supabase.from('clientes').update({ apodo: nuevo }).eq('codigo', cliente.codigo)
    if (error) return setError(error.message)
    setTexto(null)
    setError(null)
    alGuardar(nuevo)
  }

  if (texto === null) return <button type="button" className="boton-apodo" onClick={() => setTexto(cliente.apodo ?? '')}>✏️ {cliente.apodo ? 'Cambiar apodo' : 'Poner apodo'}</button>
  return (
    <span className="editar-apodo">
      <input value={texto} onChange={e => setTexto(e.target.value)} placeholder="Ej: Don Lucho" autoFocus maxLength={40}
        onKeyDown={e => e.key === 'Enter' && guardar(e)} aria-label="Apodo del cliente" />
      <button type="button" onClick={guardar}>Guardar</button>
      <button type="button" onClick={() => setTexto(null)} aria-label="Cancelar">✕</button>
      {error && <small className="error">{error}</small>}
    </span>
  )
}
