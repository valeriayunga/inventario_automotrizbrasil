import { Fragment, useEffect, useState } from 'react'
import { createPortal } from 'react-dom'
import { useNavigate } from 'react-router-dom'
import { supabase } from '../supabase'
import Cargando from '../Cargando'
import { contar, marcas } from '../marcas'
import { logoDe } from '../etiquetas'
import { DIA, bajoMinimo, quePedir, ventasReales } from '../prediccion'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const GRUPOS = [['carro', 'Carro'], ['sistema', 'Sistema'], ['tipo', 'Tipo']]
// Días de ventas que hacen falta para que las predicciones tengan sentido.
const DIAS_PEDIR = 60
const DIAS_QUIETOS = 180

// Supabase devuelve máximo 1000 filas por consulta, así que se piden por bloques.
async function todas(tabla, columnas, orden) {
  const filas = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await supabase.from(tabla).select(columnas).order(orden).range(desde, desde + 999)
    if (error) throw error
    filas.push(...data)
    if (data.length < 1000) return filas
  }
}

// Resumen del negocio. Los filtros de arriba (carro, sistema, tipo) cambian todo lo de abajo.
// Las ventas salen de las facturas del SRI (backend/facturas_sri.py) y, antes de eso, del stock (supabase/ventas.sql).
export default function Dashboard() {
  const [productos, setProductos] = useState(null)
  const [ventas, setVentas] = useState([])
  const [filtros, setFiltros] = useState([])
  const [elegidos, setElegidos] = useState({})
  const [error, setError] = useState(null)
  const irAlCatalogo = useNavigate()
  const [ver, setVer] = useState(null) // qué cuadrito está abierto para ver sus repuestos

  useEffect(() => {
    todas('productos', 'codigo,nombre,stock,costo_promedio,precio_1,etiquetas,stock_minimo', 'codigo').then(setProductos, e => setError(e.message))
    todas('ventas', 'fecha,codigo,cantidad,precio,origen', 'id').then(v => setVentas(ventasReales(v)), e => setError(e.message))
    supabase.from('filtros').select('grupo,nombre').order('orden').then(({ data }) => setFiltros(data ?? []))
  }, [])

  if (error) return <p className="error">Error: {error}</p>
  if (!productos) return <Cargando />

  const lista = productos.filter(p => GRUPOS.every(([g]) => !elegidos[g] || p.etiquetas?.includes(`${g}:${elegidos[g]}`)))
  const codigos = new Set(lista.map(p => p.codigo))
  const vendidas = ventas.filter(v => codigos.has(v.codigo))
  // Desde cuándo hay ventas guardadas (de todo, no solo lo filtrado).
  const primera = ventas.length ? Math.min(...ventas.map(v => +new Date(v.fecha))) : Date.now()
  const diasDeVentas = Math.floor((Date.now() - primera) / DIA)
  const hayFiltro = Object.values(elegidos).some(Boolean)
  const elegir = (g, v) => setElegidos(e => ({ ...e, [g]: v }))

  return (
    <div className="dash">
      <header className="dash-cabeza">
        <h2>Resumen del negocio</h2>
        <div className="dash-filtros">
          {GRUPOS.map(([g, titulo]) => (
            <select key={g} value={elegidos[g] ?? ''} aria-label={`Filtrar por ${titulo}`} className={elegidos[g] ? 'activo' : ''}
              onChange={e => elegir(g, e.target.value)}>
              <option value="">{titulo}: todos</option>
              {filtros.filter(f => f.grupo === g).map(f => <option key={f.nombre}>{f.nombre}</option>)}
            </select>
          ))}
          {hayFiltro && <button className="dash-quitar" onClick={() => irAlCatalogo('/', { state: { filtros: elegidos } })}>🔎 Ver en el catálogo</button>}
          {hayFiltro && <button className="dash-quitar" onClick={() => setElegidos({})}>✕ Quitar filtros</button>}
        </div>
      </header>

      <div className="dash-tiles">
        {Object.entries(CUADROS).map(([k, c], i) => <Fragment key={k}>
          {i === 2 && <ValorOculto valor={lista.reduce((s, p) => s + Math.max(p.stock, 0) * p.costo_promedio, 0)} />}
          <Tile {...c} valor={lista.filter(c.filtro).length.toLocaleString('es')} abierto={ver === k} alTocar={() => setVer(ver === k ? null : k)} />
        </Fragment>)}
      </div>
      {ver && <ListaRepuestos titulo={CUADROS[ver].titulo} filas={lista.filter(CUADROS[ver].filtro)} alCerrar={() => setVer(null)} />}

      <Efectivo />
      <VentasPorMes ventas={vendidas} />

      <div className="dash-dos">
        <PorMarca productos={lista} filtros={filtros} carro={elegidos.carro} alElegir={c => elegir('carro', c)} />
        <div className="dash-columna">
          <QuePedir productos={lista} ventas={vendidas} dias={diasDeVentas} />
          <SinMovimiento productos={lista} ventas={vendidas} dias={diasDeVentas} />
        </div>
      </div>

      <MasVendidos productos={lista} ventas={vendidas} />
      <MasDinero productos={lista} />
    </div>
  )
}

// Cuadritos de arriba: al tocarlos se ven los repuestos que cuentan.
const CUADROS = {
  agotados: { titulo: 'Agotados', estado: 'critico', icono: '✕', filtro: p => p.stock <= 0 },
  bajo: { titulo: 'Bajo el mínimo', estado: 'bajo', icono: '⚠', filtro: bajoMinimo },
  todos: { titulo: 'Productos', chico: true, filtro: () => true },
}
const MAX_FILAS = 300

function Tile({ titulo, valor, estado = '', icono, chico, abierto, alTocar }) {
  return (
    <button className={`dash-tile ${estado} ${chico ? 'chico' : ''} ${abierto ? 'abierto' : ''}`} onClick={alTocar} aria-expanded={abierto}>
      <span>{icono && <i aria-hidden="true">{icono}</i>}{titulo}</span>
      <b>{valor}</b>
      <small>{abierto ? '▲ Ocultar' : '▼ Ver cuáles'}</small>
    </button>
  )
}

function ListaRepuestos({ titulo, filas, alCerrar }) {
  const orden = [...filas].sort((a, b) => a.stock - b.stock)
  return (
    <section className="dash-caja">
      <div className="dash-periodo"><h3>{titulo} ({filas.length})</h3><button onClick={alCerrar}>✕ Cerrar</button></div>
      {filas.length === 0 ? <p className="dash-nota">No hay ninguno.</p> : (
        <table className="dash-tabla">
          <thead><tr><th>Repuesto</th><th>Stock</th><th>Mínimo</th></tr></thead>
          <tbody>{orden.slice(0, MAX_FILAS).map(p => (
            <tr key={p.codigo}><td><small>{p.codigo}</small> {p.nombre}</td>
              <td className={p.stock <= 0 ? 'dash-falta' : ''}>{p.stock}</td>
              <td className={bajoMinimo(p) ? 'dash-falta' : ''}>{p.stock_minimo ?? '—'}</td></tr>
          ))}</tbody>
        </table>
      )}
      {filas.length > MAX_FILAS && <p className="dash-nota">Se ven los primeros {MAX_FILAS}. Usa los filtros de arriba para ver menos.</p>}
    </section>
  )
}

// El valor del inventario no se ve hasta tocar "Ver" (para que no se lea de pasada).
function ValorOculto({ valor }) {
  const [ver, setVer] = useState(false)
  return (
    <div className="dash-tile">
      <span>Valor del inventario (al costo)</span>
      <b>{ver ? dinero(valor) : '$ • • • • •'}</b>
      <button className="dash-ver" onClick={() => setVer(!ver)}>{ver ? 'Ocultar' : '👁 Ver'}</button>
    </div>
  )
}

const MESES = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic']

// Barras de lo vendido: cada día de la semana (lunes a domingo) o del mes elegido, o cada mes del año.
const DIAS_SEMANA = ['dom', 'lun', 'mar', 'mié', 'jue', 'vie', 'sáb']
const MODOS = { semana: 'Por semana', mes: 'Por mes', anio: 'Por año' }

function VentasPorMes({ ventas }) {
  const [sobre, setSobre] = useState(null)
  const [modo, setModo] = useState('semana')
  const [dia, setDia] = useState(null) // cualquier día del periodo elegido
  const ultima = ventas.reduce((m, v) => v.fecha > m ? v.fecha : m, '')
  const elegido = dia ?? (ultima ? new Date(ultima.slice(0, 10) + 'T12:00') : new Date())

  const barras = modo === 'anio'
    ? Array.from({ length: 12 }, (_, m) => ({ clave: m, nombre: MESES[m], largo: `${MESES[m]} ${elegido.getFullYear()}`,
        es: d => d.getFullYear() === elegido.getFullYear() && d.getMonth() === m }))
    : diasDel(modo, elegido).map(d => ({ clave: isoDia(d), nombre: modo === 'semana' ? `${DIAS_SEMANA[d.getDay()]} ${d.getDate()}` : String(d.getDate()),
        largo: fechaBonita(isoDia(d)), es: x => isoDia(x) === isoDia(d) }))
  for (const b of barras) { b.total = 0; b.unidades = 0 }
  for (const v of ventas) {
    const d = new Date(v.fecha)
    const b = barras.find(x => x.es(d))
    if (b) { b.total += v.cantidad * v.precio; b.unidades += v.cantidad }
  }
  const mover = paso => { setSobre(null); setDia(modo === 'semana'
    ? new Date(elegido.getFullYear(), elegido.getMonth(), elegido.getDate() + 7 * paso)
    : modo === 'mes' ? new Date(elegido.getFullYear(), elegido.getMonth() + paso, 1)
      : new Date(elegido.getFullYear() + paso, 0, 1)) }
  const titulo = modo === 'semana' ? `Semana del ${barras[0].largo} al ${barras[6].largo}`
    : modo === 'mes' ? elegido.toLocaleDateString('es', { month: 'long', year: 'numeric' }) : String(elegido.getFullYear())
  const totalPeriodo = barras.reduce((a, b) => a + b.total, 0)
  const max = Math.max(...barras.map(m => m.total), 1)
  const W = 1100, H = 230, abajo = 24, arriba = 22, ancho = W / barras.length

  return (
    <details className="dash-caja dash-plegable" open>
      <summary>Ventas · {titulo}: {dinero(totalPeriodo)}</summary>
      <div className="dash-periodo">
        {Object.entries(MODOS).map(([k, nombre]) => (
          <button key={k} className={k === modo ? 'activo' : ''} onClick={() => { setModo(k); setSobre(null) }}>{nombre}</button>
        ))}
        <span className="dash-elegir">
          <button onClick={() => mover(-1)} aria-label="Anterior">‹</button>
          <b>{titulo}</b>
          <button onClick={() => mover(1)} aria-label="Siguiente">›</button>
        </span>
      </div>
      {ventas.length === 0 ? <p className="dash-nota">Todavía no hay ventas.</p> : (
        <div className="dash-grafico">
          <svg viewBox={`0 0 ${W} ${H}`} role="img" aria-label={`Ventas: ${titulo}`}>
            <line className="dash-base" x1="0" x2={W} y1={H - abajo} y2={H - abajo} />
            {barras.map((m, i) => {
              const h = (m.total / max) * (H - abajo - arriba)
              const x = i * ancho
              const hueco = Math.min(14, ancho * 0.15)
              return (
                <g key={m.clave} onMouseEnter={() => setSobre(i)} onMouseLeave={() => setSobre(null)}>
                  <rect className="dash-hit" x={x} y="0" width={ancho} height={H} />
                  {m.total > 0 && <path className={`dash-barra ${sobre === i ? 'sobre' : ''}`}
                    d={`M${x + hueco} ${H - abajo} V${H - abajo - h + 4} q0 -4 4 -4 h${ancho - 2 * hueco - 8} q4 0 4 4 V${H - abajo} Z`} />}
                  {m.total > 0 && barras.length <= 12 && <text className="dash-etq" x={x + ancho / 2} y={H - abajo - h - 6}>{'$' + Math.round(m.total).toLocaleString('es')}</text>}
                  <text className="dash-eje" x={x + ancho / 2} y={H - 6}>{m.nombre}</text>
                </g>
              )
            })}
          </svg>
          {sobre !== null && barras[sobre].total > 0 && (
            <div className="dash-tooltip" style={{ left: `${((sobre + 0.5) / barras.length) * 100}%` }}>
              <b>{barras[sobre].largo}</b>
              <span>{dinero(barras[sobre].total)}</span>
              <span>{barras[sobre].unidades} unidades</span>
            </div>
          )}
        </div>
      )}
    </details>
  )
}

// Efectivo de las facturas (forma de pago 01): lo de cada día de la semana (lunes a domingo)
// o del mes que se elija, y cuánto falta depositar en el banco.
const isoDia = d => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
const fechaBonita = f => new Date(f + 'T12:00').toLocaleDateString('es', { weekday: 'short', day: 'numeric', month: 'long' })

function diasDel(modo, d) {
  const desde = modo === 'semana'
    ? new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7) // lunes
    : new Date(d.getFullYear(), d.getMonth(), 1)
  const n = modo === 'semana' ? 7 : new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate()
  return Array.from({ length: n }, (_, i) => new Date(desde.getFullYear(), desde.getMonth(), desde.getDate() + i))
}

function Efectivo() {
  const [facturas, setFacturas] = useState(null)
  const [deposito, setDeposito] = useState(undefined) // el último "Ya deposité"
  const [error, setError] = useState(null)
  const [modo, setModo] = useState('semana')
  const [dia, setDia] = useState(null) // cualquier día de la semana o del mes elegido
  const [imprimir, setImprimir] = useState(false)

  useEffect(() => {
    todas('facturas', 'clave,fecha,numero,efectivo,total', 'clave').then(setFacturas, e => setError(e.message))
    supabase.from('depositos').select('hasta,efectivo').order('id', { ascending: false }).limit(1)
      .then(({ data, error }) => error ? setError(error.message) : setDeposito(data[0] ?? null))
  }, [])

  if (error) return <section className="dash-caja"><h3>Efectivo</h3><p className="dash-nota">No se pudo leer: {error}</p></section>
  if (!facturas || deposito === undefined || facturas.length === 0) return null // sin facturas del SRI todavía

  const ultima = facturas.reduce((m, f) => f.fecha > m ? f.fecha : m, '')
  const elegido = dia ?? new Date(ultima + 'T12:00')
  const porDia = {}
  for (const f of facturas) {
    const x = (porDia[f.fecha] ??= { efectivo: 0, total: 0 })
    x.efectivo += Number(f.efectivo)
    x.total += Number(f.total)
  }
  const dias = diasDel(modo, elegido).map(d => ({ fecha: isoDia(d), ...(porDia[isoDia(d)] ?? { efectivo: 0, total: 0 }) }))
  const suma = k => dias.reduce((a, d) => a + d[k], 0)
  const enEfectivo = facturas.filter(f => f.efectivo > 0 && f.fecha >= dias[0].fecha && f.fecha <= dias.at(-1).fecha)
    .sort((a, b) => a.numero.localeCompare(b.numero))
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

  async function yaDeposite() {
    if (!confirm(`¿Ya depositaste ${dinero(porDepositar)}? Se pone en cero hasta el ${fechaBonita(ultima)}.`)) return
    const { error } = await supabase.from('depositos').insert({ hasta: ultima, efectivo: porDepositar })
    if (error) setError(error.message)
    else setDeposito({ hasta: ultima, efectivo: porDepositar })
  }

  return (
    <details className="dash-caja dash-plegable" open>
      <summary>Efectivo · por depositar {dinero(porDepositar)}</summary>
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
        <tfoot><tr><th>Total a depositar</th><th></th><th>{dinero(suma('efectivo'))}</th></tr></tfoot>
      </table>
      {enEfectivo.length === 0 && <p className="dash-nota">No hay facturas en efectivo en estas fechas.</p>}
      {enEfectivo.length > 0 && <button className="dash-quitar" onClick={() => setImprimir(true)}>🖨️ Imprimir hoja de depósito</button>}
      {imprimir && <HojaDeposito facturas={enEfectivo} onCerrar={() => setImprimir(false)} />}
      <p className="dash-nota">
        Facturas cargadas hasta el {fechaBonita(ultima)}.
        {deposito && ` Último depósito: hasta el ${fechaBonita(deposito.hasta)}.`}
        {porDepositar > 0 && <> <button className="dash-quitar" onClick={yaDeposite}>✓ Ya deposité {dinero(porDepositar)}</button></>}
      </p>
    </details>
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

// Cuántos repuestos hay por marca de carro, con su logo. Clic en una marca = filtro Carro de arriba.
function PorMarca({ productos, filtros, carro, alElegir }) {
  const filas = contar(productos, marcas).filter(([m]) => m !== 'Sin marca')
  const max = Math.max(...filas.map(f => f[1]), 1)
  // Mercedes y VW tienen modelos: su filtro es "Mercedes (todos)".
  const filtroDe = m => filtros.find(f => f.grupo === 'carro' && (f.nombre === m || f.nombre === `${m} (todos)`))?.nombre
  return (
    <section className="dash-caja">
      <h3>Repuestos por marca de carro</h3>
      <ul className="dash-marcas">
        {filas.map(([m, n]) => {
          const f = filtroDe(m)
          return (
            <li key={m}>
              <button disabled={!f} className={f && f === carro ? 'elegida' : ''} title={`${m}: ${n} repuestos`}
                onClick={() => alElegir(f === carro ? '' : f)}>
                <span className="dash-logo"><img src={logoDe(m)} alt="" loading="lazy" onError={e => { e.currentTarget.style.visibility = 'hidden' }} /></span>
                <span className="dash-marca">{m}</span>
                <span className="dash-pista"><span style={{ width: `${(n / max) * 100}%` }} /></span>
                <b>{n.toLocaleString('es')}</b>
              </button>
            </li>
          )
        })}
      </ul>
      {filas.length === 0 && <p className="dash-nota">No hay repuestos con esos filtros.</p>}
    </section>
  )
}

// Aviso de "todavía faltan ventas guardadas", con la fecha en que se activa.
function Esperando({ dias, hacen, que }) {
  const fecha = new Date(Date.now() + Math.max(hacen - dias, 0) * DIA).toLocaleDateString('es', { day: 'numeric', month: 'long' })
  return (
    <div className="dash-espera">
      <p>{que} desde el <b>{fecha}</b>.</p>
      <span className="dash-pista"><span style={{ width: `${Math.min(dias / hacen, 1) * 100}%` }} /></span>
    </div>
  )
}

// Lo que está bajo su mínimo sale desde ya; lo de las ventas, cuando haya DIAS_PEDIR días de ventas.
function QuePedir({ productos, ventas, dias }) {
  const conVentas = dias >= DIAS_PEDIR
  const todas = quePedir(productos, ventas, { conVentas })
  const filas = todas.slice(0, 15)
  return (
    <section className="dash-caja">
      <h3>Qué hay que pedir{todas.length > 0 && ` (${todas.length})`}</h3>
      {filas.length === 0 ? <p className="dash-nota">{conVentas ? 'Todo alcanza para más de un mes.' : 'Nada está bajo su mínimo.'}</p> : (
        <table className="dash-tabla">
          <thead><tr><th>Repuesto</th><th>Stock</th><th>Mínimo</th>{conVentas && <><th>Se venden al mes</th><th>Alcanza para</th></>}</tr></thead>
          <tbody>{filas.map(p => (
            <tr key={p.codigo}><td><small>{p.codigo}</small> {p.nombre}</td><td>{p.stock}</td>
              <td className={bajoMinimo(p) ? 'dash-falta' : ''}>{p.stock_minimo ?? '—'}</td>
              {conVentas && <><td>{p.porMes ? Math.round(p.porMes) : '—'}</td>
                <td>{p.alcanza == null ? '—' : p.alcanza < 1 ? 'Ya no hay' : `${Math.round(p.alcanza)} días`}</td></>}</tr>
          ))}</tbody>
        </table>
      )}
      {!conVentas && <Esperando dias={dias} hacen={DIAS_PEDIR} que="Además, avisará de los repuestos que se venden rápido" />}
    </section>
  )
}

// Repuestos con stock que no se venden hace 6 meses: plata parada.
function SinMovimiento({ productos, ventas, dias }) {
  const vendidos = new Set(ventas.filter(v => Date.now() - new Date(v.fecha) <= DIAS_QUIETOS * DIA).map(v => v.codigo))
  const quietos = productos.filter(p => p.stock > 0 && !vendidos.has(p.codigo))
    .map(p => ({ ...p, valor: p.stock * p.costo_promedio })).sort((a, b) => b.valor - a.valor)
  return (
    <section className="dash-caja">
      <h3>Sin moverse en 6 meses</h3>
      {dias < DIAS_QUIETOS ? <Esperando dias={dias} hacen={DIAS_QUIETOS} que="Mostrará los repuestos que no se venden hace 6 meses" /> : (
        <>
          <p className="dash-nota">{quietos.length} repuestos · {dinero(quietos.reduce((s, p) => s + p.valor, 0))} parados (al costo)</p>
          <table className="dash-tabla">
            <thead><tr><th>Repuesto</th><th>Stock</th><th>Valor</th></tr></thead>
            <tbody>{quietos.slice(0, 15).map(p => (
              <tr key={p.codigo}><td><small>{p.codigo}</small> {p.nombre}</td><td>{p.stock}</td><td>{dinero(p.valor)}</td></tr>
            ))}</tbody>
          </table>
        </>
      )}
    </section>
  )
}

function MasVendidos({ productos, ventas }) {
  const nombre = Object.fromEntries(productos.map(p => [p.codigo, p.nombre]))
  const n = {}
  for (const v of ventas) {
    const f = (n[v.codigo] ??= { codigo: v.codigo, unidades: 0, total: 0 })
    f.unidades += v.cantidad
    f.total += v.cantidad * v.precio
  }
  const filas = Object.values(n).sort((a, b) => b.unidades - a.unidades).slice(0, 20)
  return (
    <details className="dash-caja dash-plegable">
      <summary>Top 20: más vendidos</summary>
      {filas.length === 0 ? <p className="dash-nota">Todavía no hay ventas con estos filtros.</p> : (
        <table className="dash-tabla">
          <thead><tr><th>Repuesto</th><th>Unidades</th><th>Total vendido</th></tr></thead>
          <tbody>{filas.map(f => (
            <tr key={f.codigo}><td><small>{f.codigo}</small> {nombre[f.codigo]}</td><td>{f.unidades}</td><td>{dinero(f.total)}</td></tr>
          ))}</tbody>
        </table>
      )}
    </details>
  )
}

function MasDinero({ productos }) {
  const filas = productos.filter(p => p.stock > 0).map(p => ({ ...p, valor: p.stock * p.costo_promedio }))
    .sort((a, b) => b.valor - a.valor).slice(0, 10)
  return (
    <details className="dash-caja dash-plegable">
      <summary>Top 10: más dinero en inventario</summary>
      <table className="dash-tabla">
        <thead><tr><th>Repuesto</th><th>Stock</th><th>Valor (al costo)</th></tr></thead>
        <tbody>{filas.map(p => (
          <tr key={p.codigo}><td><small>{p.codigo}</small> {p.nombre}</td><td>{p.stock}</td><td>{dinero(p.valor)}</td></tr>
        ))}</tbody>
      </table>
    </details>
  )
}

export function Kpi({ titulo, valor, tono = '' }) {
  return <div className={`kpi ${tono}`}><span>{titulo}</span><b>{valor}</b></div>
}
