import { useEffect, useState } from 'react'
import { supabase } from './supabase'
import EtiquetaEnvio from './EtiquetaEnvio'
import EtiquetaProducto from './EtiquetaProducto'

// Etiquetas que mandaron a imprimir desde el celular (supabase/impresiones.sql): de envío o de producto.
// Revisa cada 5 segundos mientras la web esté abierta; al imprimir, la etiqueta se borra de la lista.
export default function ColaImpresion() {
  const [cola, setCola] = useState([])
  const [abierta, setAbierta] = useState(null)

  const revisar = () => supabase.from('impresiones').select('*').order('creado')
    .then(({ data }) => data && setCola(data))

  useEffect(() => {
    revisar()
    const t = setInterval(revisar, 5000)
    return () => clearInterval(t)
  }, [])

  const quitar = async id => {
    await supabase.from('impresiones').delete().eq('id', id)
    setCola(c => c.filter(x => x.id !== id))
  }

  if (abierta?.tipo === 'pequena' || abierta?.tipo === 'grande') return (
    <EtiquetaProducto trabajo={abierta} onImpreso={() => quitar(abierta.id)} onCerrar={() => setAbierta(null)} />
  )
  if (abierta) return (
    <EtiquetaEnvio
      cliente={{ nombre: abierta.nombre, ruc: abierta.ruc, direccion: abierta.destino }}
      onImpreso={() => quitar(abierta.id)}
      onCerrar={() => setAbierta(null)}
    />
  )
  if (!cola.length) return null
  const e = cola[0]
  return (
    <div className="cola-impresion" role="status">
      <span>🖨️ {cola.length > 1 ? `${cola.length} etiquetas` : 'Etiqueta'} para imprimir: <b>{e.codigo ? `🏷️ ${e.codigo} ${e.nombre}` : `📦 ${e.nombre}`}</b></span>
      <button className="mas" onClick={() => setAbierta(e)}>Ver e imprimir</button>
      <button className="quitar" onClick={() => quitar(e.id)}>Quitar</button>
    </div>
  )
}
