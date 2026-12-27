import { useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { supabase, todas } from '../supabase'
import Cargando from '../Cargando'
import { diasDel, fechaBonita, isoDia } from '../fechas'

const mas = (f, n) => { const d = new Date(f + 'T12:00'); return isoDia(new Date(d.getFullYear(), d.getMonth(), d.getDate() + n)) }
const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })

// Efectivo de las facturas del SRI (forma de pago 01, sin utilización del sistema financiero):
// la hoja de la semana (lunes a domingo) o semanas que se toquen en el calendario, para imprimir y depositar en el banco.
// Las facturas las carga backend/facturas_sri.py.
export default function Efectivo() {
  const [facturas, setFacturas] = useState(null)
  const [depositos, setDepositos] = useState(undefined) // registro de "Ya deposité", el último primero
  const [error, setError] = useState(null)
  const [rango, setRango] = useState(null) // { inicio, fin } elegido en el calendario
  const [mes, setMes] = useState(null) // el mes que muestra el calendario
  const [editar, setEditar] = useState(false) // tocar días sueltos para agregar o quitar
  const [imprimir, setImprimir] = useState(false)
  const [juntando, setJuntando] = useState(false) // juntando los PDF de todas las facturas
  const [desdeNumero, setDesdeNumero] = useState(null) // imprimir desde esta factura (si está en los días elegidos)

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
  const primera = facturas.reduce((m, f) => f.fecha < m ? f.fecha : m, ultima)
  const despuesDelDeposito = deposito ? mas(deposito.hasta, 1) : primera
  const semanaUltima = diasDel('semana', new Date(ultima + 'T12:00')).map(isoDia)
  const { inicio, fin } = rango ?? { inicio: semanaUltima[0], fin: semanaUltima[5] } // lunes a sábado: el domingo casi no se vende
  const enEfectivo = facturas.filter(f => f.efectivo > 0 && f.fecha >= inicio && f.fecha <= fin)
    .sort((a, b) => a.numero.localeCompare(b.numero))
  const todasDelRango = facturas.filter(f => f.fecha >= inicio && f.fecha <= fin).sort((a, b) => a.numero.localeCompare(b.numero))
  const desde = todasDelRango.some(f => f.numero === desdeNumero) ? desdeNumero : todasDelRango[0]?.numero
  const aImprimir = todasDelRango.filter(f => f.numero >= desde)
  const totalPeriodo = enEfectivo.reduce((a, f) => a + Number(f.efectivo), 0)
  const porDepositar = facturas.filter(f => !deposito || f.fecha > deposito.hasta).reduce((a, f) => a + Number(f.efectivo), 0)
  const mesVisto = mes ?? new Date(fin + 'T12:00')

  // Tocar una semana elige solo esa; para juntar más días está "Agregar o quitar días".
  function tocarSemana(lunes, domingo) {
    setRango({ inicio: lunes, fin: domingo })
    setMes(mesVisto) // que el calendario no salte de mes si la semana termina en el siguiente
  }
  // Editar: un día de afuera estira lo verde hasta ahí; un día verde lo achica desde la orilla más cercana.
  function tocarDia(f) {
    const n = x => new Date(x + 'T12:00') / 864e5
    if (f < inicio) setRango({ inicio: f, fin })
    else if (f > fin) setRango({ inicio, fin: f })
    else if (inicio === fin) return // queda al menos un día
    else if (n(f) - n(inicio) <= n(fin) - n(f)) setRango({ inicio: mas(f, 1), fin })
    else setRango({ inicio, fin: mas(f, -1) })
    setMes(mesVisto)
  }
  function todoLoQueFalta() {
    const hoy = isoDia(new Date()) // hasta hoy, aunque falten facturas por cargar
    setRango({ inicio: despuesDelDeposito, fin: hoy > ultima ? hoy : ultima })
    setMes(null)
  }

  // El PDF (igual al del SRI) está en el lugar privado "facturas": se abre con un link de 10 minutos.
  async function verPdf(clave) {
    const ventana = window.open('', '_blank') // se abre ya, si no el navegador lo bloquea
    const { data, error } = await supabase.storage.from('facturas').createSignedUrl(`${clave}.pdf`, 600)
    if (error) { ventana?.close(); setError(`No se encontró el PDF: ${error.message}`) }
    else if (ventana) ventana.location = data.signedUrl
  }

  // Todas las facturas de las fechas elegidas (efectivo, transferencia, tarjeta) en un solo PDF para imprimir
  // de una vez, en vez de una por una en el programa de facturación.
  async function imprimirFacturas() {
    const ventana = window.open('', '_blank') // se abre ya, si no el navegador lo bloquea
    setJuntando(true)
    try {
      const { data, error } = await supabase.storage.from('facturas').createSignedUrls(aImprimir.map(f => `${f.clave}.pdf`), 600)
      if (error) throw error
      const faltan = data.filter(x => x.error)
      if (faltan.length) throw new Error(`faltan ${faltan.length} PDF`)
      const { PDFDocument } = await import('pdf-lib') // se carga solo cuando se usa
      const archivos = await Promise.all(data.map(x => fetch(x.signedUrl).then(r => r.arrayBuffer())))
      const junto = await PDFDocument.create()
      for (const archivo of archivos) {
        const pdf = await PDFDocument.load(archivo)
        for (const pagina of await junto.copyPages(pdf, pdf.getPageIndices())) junto.addPage(pagina)
      }
      const url = URL.createObjectURL(new Blob([await junto.save()], { type: 'application/pdf' }))
      if (ventana) ventana.location = url
    } catch (e) {
      ventana?.close()
      setError(`No se pudieron juntar las facturas: ${e.message}`)
    }
    setJuntando(false)
  }

  // "Ya deposité" vale hasta el último día que se está viendo (o la última factura).
  const hastaElegida = fin < ultima ? fin : ultima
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
      <div className="efectivo-cuerpo">
      <div className="efectivo-tabla">
      <h3>Del {fechaBonita(inicio)} al {fechaBonita(fin)}</h3>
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
        {todasDelRango.length > 0 && (
          <span className="dash-desde">
            <label>Desde la factura{' '}
              <select value={desde} onChange={e => setDesdeNumero(e.target.value)}>
                {todasDelRango.map(f => <option key={f.clave} value={f.numero}>F# {Number(f.numero.slice(-9))} ({fechaBonita(f.fecha)})</option>)}
              </select>
            </label>
            <button className="dash-boton" disabled={juntando} onClick={imprimirFacturas}>
              {juntando ? 'Juntando facturas…' : `🧾 Imprimir ${aImprimir.length === todasDelRango.length ? 'todas las' : aImprimir.length} facturas${aImprimir.length === todasDelRango.length ? ` (${aImprimir.length})` : ''}`}</button>
          </span>
        )}
        {aDepositar > 0 && <button className="dash-boton verde" onClick={yaDeposite}>✓ Ya deposité {dinero(aDepositar)}</button>}
      </div>
      {imprimir && <HojaDeposito facturas={enEfectivo} onCerrar={() => setImprimir(false)} />}
      </div>
      <aside className="efectivo-calendario">
        <Calendario mes={mesVisto} onMes={p => setMes(new Date(mesVisto.getFullYear(), mesVisto.getMonth() + p, 1))}
          inicio={inicio} fin={fin} pagadoHasta={deposito?.hasta} onSemana={tocarSemana} onDia={editar && tocarDia} />
        <p className="dash-nota">{editar ? 'Toca un día de afuera para agregarlo, o un día verde para quitarlo.'
          : 'Toca una semana para verla. Para juntar más días usa el botón de abajo.'}</p>
        <button className="dash-boton blanco" onClick={() => setEditar(!editar)}>{editar ? '✓ Listo' : '✏️ Agregar o quitar días'}</button>
        {porDepositar > 0 && <button className="dash-boton" onClick={todoLoQueFalta}>Todo lo que falta depositar</button>}
      </aside>
      </div>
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

// Calendario del mes: cada fila es una semana y al tocarla se elige de lunes a sábado.
// Verde: lo elegido. Gris con ✓: ya depositado. Raya: la semana de hoy.
function Calendario({ mes, onMes, inicio, fin, pagadoHasta, onSemana, onDia }) {
  const hoy = isoDia(new Date())
  const semanas = []
  for (let l = diasDel('semana', new Date(mes.getFullYear(), mes.getMonth(), 1))[0]; l <= new Date(mes.getFullYear(), mes.getMonth() + 1, 0); l = new Date(l.getFullYear(), l.getMonth(), l.getDate() + 7))
    semanas.push(diasDel('semana', l))
  return (
    <div className="calendario">
      <div className="cal-cabeza">
        <button onClick={() => onMes(-1)} aria-label="Mes anterior">‹</button>
        <b>{mes.toLocaleDateString('es', { month: 'long', year: 'numeric' })}</b>
        <button onClick={() => onMes(1)} aria-label="Mes siguiente">›</button>
      </div>
      <table>
        <thead><tr>{['L', 'M', 'M', 'J', 'V', 'S', 'D'].map((x, i) => <th key={i}>{x}</th>)}</tr></thead>
        <tbody>{semanas.map(s => {
          const f = s.map(isoDia)
          return (
            <tr key={f[0]} className={f.includes(hoy) ? 'hoy' : ''} {...!onDia && {
              tabIndex: 0, role: 'button', 'aria-label': `Semana del ${fechaBonita(f[0])} al ${fechaBonita(f[5])}`,
              onClick: () => onSemana(f[0], f[5]), onKeyDown: e => e.key === 'Enter' && onSemana(f[0], f[5]),
            }}>
              {s.map((d, i) => (
                <td key={f[i]} className={[d.getMonth() !== mes.getMonth() && 'fuera', f[i] >= inicio && f[i] <= fin && 'elegido',
                  pagadoHasta && f[i] <= pagadoHasta && 'pagado'].filter(Boolean).join(' ')}>
                  {onDia && !(pagadoHasta && f[i] <= pagadoHasta) ? <button onClick={() => onDia(f[i])} aria-label={fechaBonita(f[i])}>{d.getDate()}</button> : d.getDate()}</td>
              ))}
            </tr>
          )
        })}</tbody>
      </table>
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
