import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { TIENDA, cedula } from './tienda'

// Etiqueta para pegar en la caja de repuestos que se envía: cliente, cédula (sin 001), destino y remitente.
// El destino se puede cambiar antes de imprimir (a veces va a una agencia o a otra ciudad).
// Al imprimir solo sale la etiqueta (ver @media print en index.css).
// onImpreso (opcional): avisa que ya se mandó a la impresora (la usa ColaImpresion).
export default function EtiquetaEnvio({ cliente, onCerrar, onImpreso }) {
  const [chica, setChica] = useState(false) // pequeña: para paquetes chicos
  const [destino, setDestino] = useState([cliente.direccion, cliente.ciudad].filter(Boolean).join(', '))

  useEffect(() => {
    const antes = document.title
    document.title = `Envio - ${cliente.nombre}`
    return () => { document.title = antes }
  }, [cliente])

  return createPortal(
    <div className="documento-fondo">
      <div className="documento-barra">
        <label className="etiqueta-destino">Destino
          <input value={destino} onChange={e => setDestino(e.target.value)} placeholder="Ciudad, dirección o agencia" />
        </label>
        <div className="tamano" role="group" aria-label="Tamaño">
          <button aria-pressed={!chica} onClick={() => setChica(false)}>Grande</button>
          <button aria-pressed={chica} onClick={() => setChica(true)}>Pequeña</button>
        </div>
        <button className="mas" onClick={() => { window.print(); onImpreso?.() }}>🖨️ Imprimir</button>
        <button className="cerrar" onClick={onCerrar} aria-label="Cerrar">✕</button>
      </div>

      <article className={chica ? 'etiqueta-envio chica' : 'etiqueta-envio'}>
        <small>PARA</small>
        <h1>{cliente.nombre}</h1>
        {cliente.ruc && <p className="etiqueta-ci">C.I. {cedula(cliente.ruc)}</p>}
        <small>DESTINO</small>
        <h2>{destino || '—'}</h2>
        <div className="etiqueta-remitente">
          <img src="/logo.webp" alt={TIENDA.nombre} />
          <div>
            <small>REMITENTE</small>
            <b>{TIENDA.remitente}</b>
            <span>{[TIENDA.nombre, TIENDA.direccion, TIENDA.ciudad].filter(Boolean).join(' · ')}</span>
          </div>
        </div>
      </article>
    </div>,
    document.body,
  )
}
