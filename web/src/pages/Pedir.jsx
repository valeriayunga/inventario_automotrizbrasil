import { useEffect, useState } from 'react'
import { todas } from '../supabase'
import Cargando from '../Cargando'
import { MARCAS_VENTA, OTRAS, marcaIndices, marcas } from '../marcas'
import { deGrupo } from '../etiquetas'
import { CARO, otroMes, sugerirPedido, ventasReales } from '../prediccion'

// Página "Qué pedir": sugerencias de pedido y tipos de repuesto que faltan de Scania e Hino.
export default function Pedir() {
  const [productos, setProductos] = useState(null)
  const [ventas, setVentas] = useState([])
  const [error, setError] = useState(null)
  useEffect(() => {
    todas('productos', 'codigo,nombre,stock,precio_1,etiquetas,stock_minimo', 'codigo').then(setProductos, e => setError(e.message))
    todas('ventas', 'fecha,codigo,cantidad,precio,origen', 'id').then(v => setVentas(ventasReales(v)), e => setError(e.message))
  }, [])
  if (error) return <p className="error">Error: {error}</p>
  if (!productos) return <Cargando />
  return (
    <div className="dash">
      <SugerenciasPedido productos={productos} ventas={ventas} />
      <TiposQueFaltan productos={productos} ventas={ventas} />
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
  const tipos = Object.entries(Object.groupBy(lista, tipoDe))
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

