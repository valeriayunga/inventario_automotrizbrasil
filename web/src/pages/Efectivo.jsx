import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { supabase, todas } from '../supabase'
import Cargando from '../Cargando'
import { diasDel, fechaBonita, isoDia } from '../fechas'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })

// Efectivo de las facturas del SRI (forma de pago 01, sin utilización del sistema financiero):
// la hoja de cada semana (lunes a domingo) o mes, para imprimir y depositar en el banco.
// Las facturas las carga backend/facturas_sri.py.
export default function Efectivo() {
  const [facturas, setFacturas] = useState(null)
  const [depositos, setDepositos] = useState(undefined) // registro de "Ya deposité", el último primero
  const [error, setError] = useState(null)
  const [modo, setModo] = useState('semana')
  const [dia, setDia] = useState(null) // cualquier día de la semana o del mes elegido
  const [imprimir, setImprimir] = useState(false)

  useEffect(() => {
    todas('facturas', 'clave,fecha,numero,efectivo,total', 'clave').then(setFacturas, e => setError(e.message))
    supabase.from('depositos').select('id,hasta,efectivo,creado').order('id', { ascending: false })
      .then(({ data, error }) => error ? setError(error.message) : setDepositos(data))
  }, [])

  if (error) return <p className="error">No se pudo leer: {error}</p>
  if (!facturas || depositos === undefined) return <Cargando />
  const deposito = depositos[0]
  if (facturas.length === 0) return <p className="dash-nota">Todavía no hay facturas del SRI cargadas.</p>

  const ultima = facturas.reduce((m, f) => f.fecha > m ? f.fecha : m, '')
  const elegido = dia ?? new Date(ultima + 'T12:00')
  const dias = diasDel(modo, elegido).map(d => ({ fecha: isoDia(d) }))
  const enEfectivo = facturas.filter(f => f.efectivo > 0 && f.fecha >= dias[0].fecha && f.fecha <= dias.at(-1).fecha)
    .sort((a, b) => a.numero.localeCompare(b.numero))
  const totalPeriodo = enEfectivo.reduce((a, f) => a + Number(f.efectivo), 0)
  const porDepositar = facturas.filter(f => !deposito || f.fecha > deposito.hasta).reduce((a, f) => a + Number(f.efectivo), 0)
  const mover = paso => setDia(modo === 'semana'
    ? new Date(elegido.getFullYear(), elegido.getMonth(), elegido.getDate() + 7 * paso)
    : new Date(elegido.getFullYear(), elegido.getMonth() + paso, 1))
  const titulo = modo === 'semana'
    ? `Semana del ${fechaBonita(dias[0].fecha)} al ${fechaBonita(dias[6].fecha)}`
    : elegido.toLocaleDateString('es', { month: 'long', year: 'numeric' })

  // El PDF (igual al del SRI) está en el lugar privado "facturas": se abre con un link de 10 minutos.
  async function verPdf(clave) {
    const ventana = window.open('', '_blank') // se abre ya, si no el navegador lo bloquea
    const { data, error } = await supabase.storage.from('facturas').createSignedUrl(`${clave}.pdf`, 600)
    if (error) { ventana?.close(); setError(`No se encontró el PDF: ${error.message}`) }
    else if (ventana) ventana.location = data.signedUrl
  }

  // "Ya deposité" vale hasta el último día de la semana o mes que se está viendo (o la última factura).
  const hastaElegida = dias.at(-1).fecha < ultima ? dias.at(-1).fecha : ultima
  const aDepositar = facturas.filter(f => (!deposito || f.fecha > deposito.hasta) && f.fecha <= hastaElegida)
    .reduce((a, f) => a + Number(f.efectivo), 0)

  async function yaDeposite() {
    if (!confirm(`¿Ya depositaste ${dinero(aDepositar)}? Queda pagado todo hasta el ${fechaBonita(hastaElegida)}.`)) return
    const { data, error } = await supabase.from('depositos').insert({ hasta: hastaElegida, efectivo: Math.round(aDepositar * 100) / 100 })
      .select('id,hasta,efectivo,creado').single()
    if (error) setError(error.message)
    else setDepositos([data, ...depositos])
  }

  return (
    <div className="dash efectivo">
      <header className="dash-cabeza"><h2>Efectivo</h2></header>
      <section className="dash-caja efectivo-arriba">
        <span>Por depositar en el banco</span>
        <b>{dinero(porDepositar)}</b>
        <small>
          Facturas cargadas hasta el {fechaBonita(ultima)}.
          {deposito && ` Último depósito: hasta el ${fechaBonita(deposito.hasta)}.`}
        </small>
      </section>

      <section className="dash-caja">
      <div className="dash-periodo">
        <button className={modo === 'semana' ? 'activo' : ''} onClick={() => setModo('semana')}>Por semana</button>
        <button className={modo === 'mes' ? 'activo' : ''} onClick={() => setModo('mes')}>Por mes</button>
        <span className="dash-elegir">
          <button onClick={() => mover(-1)} aria-label="Anterior">‹</button>
          <b>{titulo}</b>
          <button onClick={() => mover(1)} aria-label="Siguiente">›</button>
        </span>
      </div>
      {/* Igual que la hoja de la tienda: cada factura con efectivo (forma de pago 01) y la suma al final. */}
      <table className="dash-tabla">
        <thead><tr><th>Factura</th><th>Día</th><th>Efectivo</th></tr></thead>
        <tbody>{enEfectivo.map(f => (
          <tr key={f.clave}><td><button className="dash-link" onClick={() => verPdf(f.clave)}>📄 F# {Number(f.numero.slice(-9))}</button></td>
            <td>{fechaBonita(f.fecha)}</td><td>{dinero(Number(f.efectivo))}</td></tr>
        ))}</tbody>
        <tfoot><tr className="dash-total"><td colSpan="2">Total a depositar</td><td>{dinero(totalPeriodo)}</td></tr></tfoot>
      </table>
      {enEfectivo.length === 0 && <p className="dash-nota">No hay facturas en efectivo en estas fechas.</p>}
      <div className="dash-acciones">
        {enEfectivo.length > 0 && <button className="dash-boton" onClick={() => setImprimir(true)}>🖨️ Imprimir hoja de depósito</button>}
        {aDepositar > 0 && <button className="dash-boton verde" onClick={yaDeposite}>✓ Ya deposité {dinero(aDepositar)}</button>}
      </div>
      {imprimir && <HojaDeposito facturas={enEfectivo} onCerrar={() => setImprimir(false)} />}
      </section>

      <section className="dash-caja">
        <h3>Registro de depósitos</h3>
        {depositos.length === 0 ? <p className="dash-nota">Todavía no hay depósitos anotados.</p> : (
          <table className="dash-tabla">
            <thead><tr><th>Pagado hasta</th><th>Valor</th><th>Anotado el</th></tr></thead>
            <tbody>{depositos.map(d => (
              <tr key={d.id}><td>{fechaBonita(d.hasta)}</td><td>{dinero(Number(d.efectivo))}</td>
                <td>{new Date(d.creado).toLocaleDateString('es', { day: 'numeric', month: 'long', year: 'numeric' })}</td></tr>
            ))}</tbody>
          </table>
        )}
      </section>
    </div>
  )
}

// La hoja que antes se hacía a mano y en Excel: "Del 14 al 19 de diciembre", cada factura en
// efectivo con su valor y la suma al final. Se imprime con los estilos de .documento.
function HojaDeposito({ facturas, onCerrar }) {
  const desde = new Date(facturas[0].fecha + 'T12:00'), hasta = new Date(facturas.reduce((m, f) => f.fecha > m ? f.fecha : m, '') + 'T12:00')
  const mes = d => d.toLocaleDateString('es', { month: 'long' })
  const titulo = desde.getMonth() === hasta.getMonth()
    ? `Del ${desde.getDate()} al ${hasta.getDate()} de ${mes(hasta)} del ${hasta.getFullYear()}`
    : `Del ${desde.getDate()} de ${mes(desde)} al ${hasta.getDate()} de ${mes(hasta)} del ${hasta.getFullYear()}`
  const total = facturas.reduce((a, f) => a + Number(f.efectivo), 0)
  return createPortal(
    <div className="documento-fondo">
      <div className="documento-barra">
        <button className="mas" onClick={() => window.print()}>🖨️ Imprimir</button>
        <span>Hoja de depósito</span>
        <button className="cerrar" onClick={onCerrar} aria-label="Cerrar">✕</button>
      </div>
      <article className="documento hoja-deposito">
        <h2>{titulo.charAt(0).toUpperCase() + titulo.slice(1)}</h2>
        <table>
          <thead><tr><th>Factura</th><th>Valor</th></tr></thead>
          <tbody>{facturas.map(f => <tr key={f.clave}><td>F# {Number(f.numero.slice(-9))}</td><td>{dinero(Number(f.efectivo))}</td></tr>)}</tbody>
          <tfoot><tr><td>TOTAL</td><td>{dinero(total)}</td></tr></tfoot>
        </table>
      </article>
    </div>,
    document.body,
  )
}
