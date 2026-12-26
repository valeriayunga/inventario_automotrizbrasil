import { Fragment, useEffect, useState } from 'react'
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

// Cada periodo: cuántas barras y dónde empieza la barra i (fecha de inicio).
const PERIODOS = {
  mes: { nombre: 'Por mes', n: 12, inicio: (h, i) => new Date(h.getFullYear(), h.getMonth() - 11 + i, 1), etq: d => `${MESES[d.getMonth()]} ${String(d.getFullYear()).slice(2)}` },
  semana: { nombre: 'Por semana', n: 12, inicio: (h, i) => new Date(h.getFullYear(), h.getMonth(), h.getDate() - (h.getDay() + 6) % 7 - 7 * (11 - i)), etq: d => `${d.getDate()} ${MESES[d.getMonth()]}`, largo: 'Semana del ' },
  dia: { nombre: 'Por día', n: 14, inicio: (h, i) => new Date(h.getFullYear(), h.getMonth(), h.getDate() - 13 + i), etq: d => `${d.getDate()} ${MESES[d.getMonth()]}` },
}

// Barras verticales: cuánto se vendió por mes, semana o día, con el detalle al pasar el mouse.
function VentasPorMes({ ventas }) {
  const [sobre, setSobre] = useState(null)
  const [periodo, setPeriodo] = useState('mes')
  const P = PERIODOS[periodo]
  const hoy = new Date()
  const meses = Array.from({ length: P.n }, (_, i) => {
    const d = P.inicio(hoy, i)
    return { clave: +d, desde: d, hasta: i < P.n - 1 ? P.inicio(hoy, i + 1) : Infinity, nombre: P.etq(d), total: 0, unidades: 0 }
  })
  for (const v of ventas) {
    const d = new Date(v.fecha)
    const m = meses.find(x => d >= x.desde && d < x.hasta)
    if (m) { m.total += v.cantidad * v.precio; m.unidades += v.cantidad }
  }
  const max = Math.max(...meses.map(m => m.total), 1)
  const W = 1100, H = 230, abajo = 24, arriba = 22, ancho = W / P.n

  return (
    <section className="dash-caja">
      <div className="dash-periodo">
        <h3>Ventas {P.nombre.toLowerCase()}</h3>
        {Object.entries(PERIODOS).map(([k, x]) => (
          <button key={k} className={k === periodo ? 'activo' : ''} onClick={() => { setPeriodo(k); setSobre(null) }}>{x.nombre}</button>
        ))}
      </div>
      {ventas.length === 0 ? <p className="dash-nota">Todavía no hay ventas. Se cuentan solas cada vez que se carga el Excel y baja el stock.</p> : (
        <div className="dash-grafico">
          <svg viewBox={`0 0 ${W} ${H}`} role="img" aria-label={`Ventas ${P.nombre.toLowerCase()}`}>
            <line className="dash-base" x1="0" x2={W} y1={H - abajo} y2={H - abajo} />
            {meses.map((m, i) => {
              const h = (m.total / max) * (H - abajo - arriba)
              const x = i * ancho
              return (
                <g key={m.clave} onMouseEnter={() => setSobre(i)} onMouseLeave={() => setSobre(null)}>
                  <rect className="dash-hit" x={x} y="0" width={ancho} height={H} />
                  {m.total > 0 && <path className={`dash-barra ${sobre === i ? 'sobre' : ''}`}
                    d={`M${x + 14} ${H - abajo} V${H - abajo - h + 4} q0 -4 4 -4 h${ancho - 36} q4 0 4 4 V${H - abajo} Z`} />}
                  {m.total > 0 && <text className="dash-etq" x={x + ancho / 2} y={H - abajo - h - 6}>{'$' + Math.round(m.total).toLocaleString('es')}</text>}
                  <text className="dash-eje" x={x + ancho / 2} y={H - 6}>{m.nombre}</text>
                </g>
              )
            })}
          </svg>
          {sobre !== null && meses[sobre].total > 0 && (
            <div className="dash-tooltip" style={{ left: `${((sobre + 0.5) / P.n) * 100}%` }}>
              <b>{(P.largo ?? '') + meses[sobre].nombre}</b>
              <span>{dinero(meses[sobre].total)}</span>
              <span>{meses[sobre].unidades} unidades</span>
            </div>
          )}
        </div>
      )}
    </section>
  )
}

// Efectivo de las facturas (forma de pago 01) que todavía no se depositó en el banco.
function Efectivo() {
  const [facturas, setFacturas] = useState(null)
  const [deposito, setDeposito] = useState(undefined) // el último "Ya deposité"
  const [error, setError] = useState(null)

  useEffect(() => {
    todas('facturas', 'fecha,numero,efectivo', 'clave').then(setFacturas, e => setError(e.message))
    supabase.from('depositos').select('hasta,efectivo').order('id', { ascending: false }).limit(1)
      .then(({ data, error }) => error ? setError(error.message) : setDeposito(data[0] ?? null))
  }, [])

  if (error) return <section className="dash-caja"><h3>Efectivo por depositar</h3><p className="dash-nota">No se pudo leer: {error}</p></section>
  if (!facturas || deposito === undefined) return null
  if (facturas.length === 0) return null // todavía no se cargaron facturas del SRI

  const fechaBonita = f => new Date(f + 'T12:00').toLocaleDateString('es', { weekday: 'short', day: 'numeric', month: 'long' })
  const pendientes = facturas.filter(f => f.efectivo > 0 && (!deposito || f.fecha > deposito.hasta))
  const porDia = {}
  for (const f of pendientes) porDia[f.fecha] = (porDia[f.fecha] ?? 0) + Number(f.efectivo)
  const total = Object.values(porDia).reduce((a, b) => a + b, 0)
  const ultima = facturas.reduce((m, f) => f.fecha > m ? f.fecha : m, '')

  async function yaDeposite() {
    if (!confirm(`¿Ya depositaste ${dinero(total)}? Se pone en cero hasta el ${fechaBonita(ultima)}.`)) return
    const { error } = await supabase.from('depositos').insert({ hasta: ultima, efectivo: total })
    if (error) setError(error.message)
    else setDeposito({ hasta: ultima, efectivo: total })
  }

  return (
    <section className="dash-caja dash-efectivo">
      <div className="dash-periodo">
        <h3>Efectivo por depositar</h3>
        {total > 0 && <button onClick={yaDeposite}>✓ Ya deposité</button>}
      </div>
      <b className="dash-efectivo-total">{dinero(total)}</b>
      <p className="dash-nota">
        {deposito ? `Desde el último depósito (hasta el ${fechaBonita(deposito.hasta)}). ` : ''}
        Facturas cargadas hasta el {fechaBonita(ultima)}.
      </p>
      {total > 0 && (
        <table className="dash-tabla">
          <thead><tr><th>Día</th><th>Efectivo</th></tr></thead>
          <tbody>{Object.entries(porDia).sort().reverse().map(([d, v]) => (
            <tr key={d}><td>{fechaBonita(d)}</td><td>{dinero(v)}</td></tr>
          ))}</tbody>
        </table>
      )}
    </section>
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
