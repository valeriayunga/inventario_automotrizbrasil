import { Fragment, useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { supabase, todas } from '../supabase'
import Cargando from '../Cargando'
import { MARCAS_VENTA, OTRAS, contar, marcaIndices, marcas } from '../marcas'
import { deGrupo, logoDe } from '../etiquetas'
import { CARO, DIA, bajoMinimo, otroMes, sugerirPedido, ventasReales } from '../prediccion'
import { agrupar } from '../agrupar'
import { diasDel, fechaBonita, isoDia } from '../fechas'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const GRUPOS = [['carro', 'Carro'], ['sistema', 'Sistema'], ['tipo', 'Tipo']]
// Días de ventas que hacen falta para que las predicciones tengan sentido.
const DIAS_QUIETOS = 180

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
  const [compras, setCompras] = useState(null) // { facturas, compras, proveedores } para Compras y ventas

  useEffect(() => {
    todas('productos', 'codigo,nombre,stock,costo_promedio,precio_1,etiquetas,stock_minimo', 'codigo').then(setProductos, e => setError(e.message))
    todas('ventas', 'fecha,codigo,cantidad,precio,origen', 'id').then(v => setVentas(ventasReales(v)), e => setError(e.message))
    supabase.from('filtros').select('grupo,nombre').order('orden').then(({ data }) => setFiltros(data ?? []))
    // si todavía no hay compras cargadas, el cuadro no sale (el resto del resumen sigue)
    Promise.all([todas('facturas', 'fecha,total', 'clave'), todas('compras', 'fecha,total,ruc', 'clave'), todas('proveedores_sri', 'ruc,nombre,repuestos', 'ruc')])
      .then(([facturas, compras, proveedores]) => setCompras({ facturas, compras, proveedores }), () => {})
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

      <VentasPorMes ventas={vendidas} productos={lista} />
      <SugerenciasPedido productos={lista} ventas={vendidas} />
      <TiposQueFaltan productos={productos} ventas={ventas} />
      {compras?.compras.length > 0 && <ComprasYVentas {...compras} />}


      <div className="dash-dos">
        <PorMarca productos={lista} filtros={filtros} carro={elegidos.carro} alElegir={c => elegir('carro', c)} />
        <SinMovimiento productos={lista} ventas={vendidas} dias={diasDeVentas} />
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

function VentasPorMes({ ventas, productos }) {
  const [detalle, setDetalle] = useState(null) // { marca, titulo, barras } que se ve en la ventanita
  // índice de MARCAS_VENTA de cada repuesto (un repuesto de 2 marcas reparte la venta entre las 2)
  const marcasDe = new Map(productos.map(p => [p.codigo, marcaIndices(p)]))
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
  for (const b of barras) { b.total = 0; b.unidades = 0; b.marca = MARCAS_VENTA.map(() => 0) }
  for (const v of ventas) {
    const d = new Date(v.fecha)
    const b = barras.find(x => x.es(d))
    if (!b) continue
    ;(b.ventas ??= []).push(v)
    const valor = v.cantidad * v.precio, ms = marcasDe.get(v.codigo) ?? [OTRAS]
    b.total += valor; b.unidades += v.cantidad
    for (const m of ms) b.marca[m] += valor / ms.length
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
        <span className="dash-leyenda">{MARCAS_VENTA.map((m, i) => (
          <button key={m} className="dash-marca-boton" title={`Ver qué se vendió de ${m}`}
            onClick={() => setDetalle({ marca: i, titulo, barras })}><i className={`marca-${i}`} /> {m}</button>
        ))}</span>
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
                  {m.total > 0 && <g className={sobre === i ? 'sobre' : ''}>{pedazos(m.marca, h).map(([k, y0, alto, arriba]) => (
                    <path key={k} className={`dash-barra marca-${k} tocable`} onClick={() => setDetalle({ marca: k, titulo: m.largo, barras: [m] })} d={arriba
                      ? `M${x + hueco} ${y0} V${y0 - alto + 4} q0 -4 4 -4 h${ancho - 2 * hueco - 8} q4 0 4 4 V${y0} Z`
                      : `M${x + hueco} ${y0} V${y0 - alto} H${x + ancho - hueco} V${y0} Z`} />
                  ))}</g>}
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
              {MARCAS_VENTA.map((m, k) => barras[sobre].marca[k] > 0 && (
                <span key={m}><i className={`dash-punto marca-${k}`} /> {m}: {dinero(barras[sobre].marca[k])}</span>
              ))}
            </div>
          )}
          <table className="dash-tabla dash-solo-lector">
            <caption>Ventas por marca: {titulo}</caption>
            <thead><tr><th>Día</th>{MARCAS_VENTA.map(m => <th key={m}>{m}</th>)}<th>Total</th></tr></thead>
            <tbody>{barras.map(b => <tr key={b.clave}><td>{b.largo}</td>{b.marca.map((v, k) => <td key={k}>{dinero(v)}</td>)}<td>{dinero(b.total)}</td></tr>)}</tbody>
          </table>
        </div>
      )}
      {detalle && <VendidoDeMarca {...detalle} productos={productos} marcasDe={marcasDe} alCerrar={() => setDetalle(null)} />}
    </details>
  )

  // Pedazos de una barra, de abajo hacia arriba: [marca, y de abajo, alto, es el de arriba]. 2px de aire entre pedazos.
  function pedazos(valores, h) {
    const hay = valores.map((v, k) => [k, v]).filter(([, v]) => v > 0)
    let y = H - abajo
    return hay.map(([k, v], j) => {
      const alto = (v / valores.reduce((a, b) => a + b, 0)) * h
      const p = [k, y, Math.max(alto - (j ? 2 : 0), 1), j === hay.length - 1]
      y -= alto; if (j) p[1] -= 2
      return p
    })
  }
}

// Ventanita al tocar un color: qué tipos de repuesto se vendieron de esa marca, y cuáles exactamente.
function VendidoDeMarca({ marca, titulo, barras, productos, marcasDe, alCerrar }) {
  const ref = useRef(null)
  useEffect(() => { ref.current.showModal() }, [])
  const prod = new Map(productos.map(p => [p.codigo, p]))
  const tipos = {}
  for (const v of barras.flatMap(b => b.ventas ?? [])) {
    const ms = marcasDe.get(v.codigo) ?? [OTRAS]
    if (!ms.includes(marca)) continue
    const p = prod.get(v.codigo)
    const tipo = deGrupo(p?.etiquetas ?? [], 'tipo')[0] ?? 'Sin tipo'
    const t = tipos[tipo] ??= { tipo, total: 0, unidades: 0, repuestos: {} }
    const r = t.repuestos[v.codigo] ??= { codigo: v.codigo, nombre: p?.nombre ?? '', total: 0, unidades: 0 }
    const valor = v.cantidad * v.precio / ms.length
    t.total += valor; t.unidades += v.cantidad; r.total += valor; r.unidades += v.cantidad
  }
  const lista = Object.values(tipos).sort((a, b) => b.total - a.total)
  const total = lista.reduce((a, t) => a + t.total, 0)
  return (
    <dialog ref={ref} className="dash-dialogo" onClose={alCerrar} onClick={e => e.target === ref.current && ref.current.close()}>
      <header><i className={`dash-punto marca-${marca}`} /><h3>{MARCAS_VENTA[marca]} · {titulo}: {dinero(total)}</h3>
        <button onClick={() => ref.current.close()}>✕ Cerrar ventana</button></header>
      {lista.length === 0 ? <p className="dash-nota">No se vendió nada de esta marca.</p> : lista.map(t => (
        <details key={t.tipo}>
          <summary><span>{t.tipo}</span><b>{dinero(t.total)}</b><small>{t.unidades} u.</small></summary>
          <table className="dash-tabla">
            <tbody>{Object.values(t.repuestos).sort((a, b) => b.total - a.total).map(r => (
              <tr key={r.codigo}><td><small>{r.codigo}</small> {r.nombre}</td><td>{r.unidades} u.</td><td>{dinero(r.total)}</td></tr>
            ))}</tbody>
          </table>
        </details>
      ))}
    </dialog>
  )
}

// Compras a proveedores de repuestos y ventas (facturas del SRI) mes a mes, y a quién se compra más.
function ComprasYVentas({ facturas, compras, proveedores }) {
  const [sobre, setSobre] = useState(null)
  const ultima = compras.reduce((m, c) => c.fecha > m ? c.fecha : m, '')
  const [anio, setAnio] = useState(Number(ultima.slice(0, 4)))
  const repuestos = new Map(proveedores.filter(p => p.repuestos).map(p => [p.ruc, p.nombre]))
  const delAnio = compras.filter(c => repuestos.has(c.ruc) && c.fecha.startsWith(anio))
  const meses = MESES.map((nombre, m) => {
    const es = f => f.startsWith(`${anio}-${String(m + 1).padStart(2, '0')}`)
    return { nombre, ventas: facturas.filter(f => es(f.fecha)).reduce((a, f) => a + Number(f.total), 0),
      compras: delAnio.filter(c => es(c.fecha)).reduce((a, c) => a + Number(c.total), 0) }
  })
  const porProveedor = Object.entries(agrupar(delAnio, c => c.ruc))
    .map(([ruc, l]) => ({ nombre: repuestos.get(ruc), total: l.reduce((a, c) => a + Number(c.total), 0) }))
    .sort((a, b) => b.total - a.total).slice(0, 5)
  const max = Math.max(...meses.flatMap(m => [m.ventas, m.compras]), 1)
  const W = 1100, H = 230, abajo = 24, arriba = 22, ancho = W / 12, barra = ancho * 0.32
  const alto = v => (v / max) * (H - abajo - arriba)
  const columna = (x, v, clase) => v > 0 && <path className={`dash-barra ${clase}`}
    d={`M${x} ${H - abajo} V${H - abajo - alto(v) + 4} q0 -4 4 -4 h${barra - 8} q4 0 4 4 V${H - abajo} Z`} />

  return (
    <details className="dash-caja dash-plegable" open>
      <summary>Compras y ventas · {anio}</summary>
      <div className="dash-periodo">
        <span className="dash-leyenda"><i className="ventas" /> Ventas <i className="compras" /> Compras de repuestos</span>
        <span className="dash-elegir">
          <button onClick={() => setAnio(anio - 1)} aria-label="Año anterior">‹</button>
          <b>{anio}</b>
          <button onClick={() => setAnio(anio + 1)} aria-label="Año siguiente">›</button>
        </span>
      </div>
      <div className="dash-grafico">
        <svg viewBox={`0 0 ${W} ${H}`} role="img" aria-label={`Compras y ventas de ${anio}`}>
          <line className="dash-base" x1="0" x2={W} y1={H - abajo} y2={H - abajo} />
          {meses.map((m, i) => (
            <g key={m.nombre} onMouseEnter={() => setSobre(i)} onMouseLeave={() => setSobre(null)}>
              <rect className="dash-hit" x={i * ancho} y="0" width={ancho} height={H} />
              {columna(i * ancho + ancho / 2 - barra - 1, m.ventas, 'ventas')}
              {columna(i * ancho + ancho / 2 + 1, m.compras, 'compras')}
              <text className="dash-eje" x={i * ancho + ancho / 2} y={H - 6}>{m.nombre}</text>
            </g>
          ))}
        </svg>
        {sobre !== null && (meses[sobre].ventas > 0 || meses[sobre].compras > 0) && (
          <div className="dash-tooltip" style={{ left: `${((sobre + 0.5) / 12) * 100}%` }}>
            <b>{meses[sobre].nombre} {anio}</b>
            <span>Ventas: {dinero(meses[sobre].ventas)}</span>
            <span>Compras: {dinero(meses[sobre].compras)}</span>
          </div>
        )}
      </div>
      <table className="dash-tabla dash-solo-lector">
        <caption>Compras y ventas por mes</caption>
        <thead><tr><th>Mes</th><th>Ventas</th><th>Compras</th></tr></thead>
        <tbody>{meses.map(m => <tr key={m.nombre}><td>{m.nombre}</td><td>{dinero(m.ventas)}</td><td>{dinero(m.compras)}</td></tr>)}</tbody>
      </table>
      <h3>A quién le compras más · {anio}</h3>
      {porProveedor.length === 0 ? <p className="dash-nota">No hay compras de repuestos este año.</p> : (
        <ul className="dash-ranking">{porProveedor.map(p => (
          <li key={p.nombre}><span>{p.nombre}</span>
            <i style={{ width: `${(p.total / porProveedor[0].total) * 100}%` }} /><b>{dinero(p.total)}</b></li>
        ))}</ul>
      )}
    </details>
  )
}

// Cuántos repuestos hay por marca de carro, con su logo. Clic en una marca = filtro Carro de arriba.
function PorMarca({ productos, filtros, carro, alElegir }) {
  const filas = contar(productos, marcas).filter(([m]) => m !== 'Sin marca')
  const max = Math.max(...filas.map(f => f[1]), 1)
  // Mercedes y VW tienen modelos: su filtro es "Mercedes (todos)".
  const filtroDe = m => filtros.find(f => f.grupo === 'carro' && (f.nombre === m || f.nombre === `${m} (todos)`))?.nombre
  return (
    <details className="dash-caja dash-plegable">
      <summary>Repuestos por marca de carro</summary>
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
    </details>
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

// Sugerencias de pedido del mes elegido, por marca de carro (Scania e Hino primero, pedido del papá) y tipo de repuesto.
const PRIORIDAD = [1, 3, 2, 0, OTRAS] // Scania, Hino, VW, Mercedes, Otras
const tipoDe = p => deGrupo(p.etiquetas ?? [], 'tipo')[0] ?? 'Sin tipo'

function SugerenciasPedido({ productos, ventas }) {
  const ultima = ventas.reduce((m, v) => v.fecha > m ? v.fecha : m, '').slice(0, 7) || new Date().toISOString().slice(0, 7)
  const [mes, setMes] = useState(null)
  const [marca, setMarca] = useState(null) // índice de MARCAS_VENTA, null = todas
  const elegido = mes ?? ultima
  const nombreMes = m => new Date(m + '-15T12:00').toLocaleDateString('es', { month: 'long', year: 'numeric' })
  const corto = m => new Date(m + '-15T12:00').toLocaleDateString('es', { month: 'short' })
  const orden = p => Math.min(...marcaIndices(p).map(i => PRIORIDAD.indexOf(i)))
  const todas = sugerirPedido(productos, ventas, elegido)
  const lista = todas.filter(p => marca === null || marcaIndices(p).includes(marca))
    .sort((a, b) => orden(a) - orden(b) || Math.max(a.stock, 0) - Math.max(b.stock, 0) || b.ahora - a.ahora)
  const tipos = Object.entries(agrupar(lista, tipoDe))
    .sort((a, b) => b[1].filter(p => p.stock <= 0).length - a[1].filter(p => p.stock <= 0).length || b[1].length - a[1].length)
  return (
    <section className="dash-caja dash-sugerencias">
      <div className="dash-periodo">
        <h3>Sugerencias de pedido · {lista.length} repuestos ({lista.filter(p => p.stock <= 0).length} no hay)</h3>
        <span className="dash-elegir">
          <button onClick={() => setMes(otroMes(elegido, -1))} aria-label="Mes anterior">‹</button>
          <b>{nombreMes(elegido)}</b>
          <button onClick={() => setMes(otroMes(elegido, 1))} aria-label="Mes siguiente">›</button>
        </span>
      </div>
      <div className="dash-periodo">
        <button className={marca === null ? 'activo' : ''} onClick={() => setMarca(null)}>Todas ({todas.length})</button>
        {PRIORIDAD.map(i => (
          <button key={i} className={marca === i ? 'activo' : ''} onClick={() => setMarca(i)}>
            <i className={`dash-punto marca-${i}`} /> {MARCAS_VENTA[i]} ({todas.filter(p => marcaIndices(p).includes(i)).length})</button>
        ))}
      </div>
      <p className="dash-nota">Compara lo vendido en {nombreMes(otroMes(elegido, -1))} y {nombreMes(elegido)} con lo que hay.
        Los repuestos caros (desde ${CARO}) se sugieren de a 1.</p>
      {lista.length === 0 ? <p className="dash-nota">No hay nada que pedir.</p> : (
        <div className="dash-tipos">{tipos.map(([tipo, filas]) => {
          const noHay = filas.filter(p => p.stock <= 0).length
          return (
            <details key={tipo}>
              <summary><span>{tipo}</span><b>{filas.length} para pedir</b><small className={noHay ? 'dash-falta' : ''}>{noHay ? `✕ ${noHay} no hay` : ''}</small></summary>
              <table className="dash-tabla">
                <thead><tr><th>Repuesto</th><th>Carro</th><th>Vendido {corto(otroMes(elegido, -1))}</th><th>Vendido {corto(elegido)}</th><th>Hay</th><th>Pedir</th></tr></thead>
                <tbody>{filas.map(p => (
                  <tr key={p.codigo}><td><small>{p.codigo}</small> {p.nombre}</td>
                    <td>{marcaIndices(p).map(i => MARCAS_VENTA[i]).join(', ')}</td>
                    <td>{p.antes}</td>
                    <td>{p.ahora} {p.ahora > p.antes ? '▲' : p.ahora < p.antes ? '▼' : ''}</td>
                    <td className={p.stock <= 0 ? 'dash-falta' : 'dash-pocos'}>{p.stock <= 0 ? '✕ No hay' : `⚠ ${p.stock}`}</td>
                    <td><b>{p.pedir}</b>{p.caro && <small> (caro)</small>}</td></tr>
                ))}</tbody>
              </table>
            </details>
          )
        })}</div>
      )}
    </section>
  )
}

// Tipos de repuesto que hay de Mercedes y VW (están completos) pero faltan o son pocos de Scania e Hino.
function TiposQueFaltan({ productos, ventas }) {
  const COLS = ['Mercedes', 'VW', 'Scania', 'Hino']
  const n = {}, vendidos = {}
  const tipoDeCodigo = new Map(productos.map(p => [p.codigo, tipoDe(p)]))
  for (const p of productos) for (const m of marcas(p)) if (COLS.includes(m)) ((n[tipoDe(p)] ??= {})[m] = (n[tipoDe(p)][m] ?? 0) + 1)
  for (const v of ventas) { const t = tipoDeCodigo.get(v.codigo); if (t) vendidos[t] = (vendidos[t] ?? 0) + v.cantidad }
  const falta = (c, m) => !c[m] ? 'no' : c[m] * 4 <= Math.max(c.Mercedes ?? 0, c.VW ?? 0) ? 'pocos' : ''
  const filas = Object.entries(n).filter(([t, c]) => t !== 'Sin tipo' && (c.Mercedes || c.VW) && (falta(c, 'Scania') || falta(c, 'Hino')))
    .sort((a, b) => (vendidos[b[0]] ?? 0) - (vendidos[a[0]] ?? 0))
  return (
    <details className="dash-caja dash-plegable" open>
      <summary>Tipos de repuesto que faltan de Scania e Hino ({filas.length})</summary>
      <p className="dash-nota">Cuántos repuestos hay de cada tipo. De Mercedes y VW están todos los tipos; si de Scania o Hino no hay o hay pocos, sale marcado.
        Primero los tipos que más se venden. Ojo: algún tipo puede no usarse en esos carros.</p>
      <table className="dash-tabla">
        <thead><tr><th>Tipo</th>{COLS.map(m => <th key={m}>{m}</th>)}<th>Vendidos (todas las marcas)</th></tr></thead>
        <tbody>{filas.map(([t, c]) => (
          <tr key={t}><td>{t}</td>
            {COLS.map(m => { const f = m === 'Scania' || m === 'Hino' ? falta(c, m) : ''
              return <td key={m} className={f === 'no' ? 'dash-falta' : f ? 'dash-pocos' : ''}>{f === 'no' ? '✕ No hay' : f ? `⚠ ${c[m]} (pocos)` : c[m] ?? 0}</td> })}
            <td>{vendidos[t] ?? 0}</td></tr>
        ))}</tbody>
      </table>
    </details>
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
