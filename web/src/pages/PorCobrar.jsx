import { Fragment, useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { agregarItem, apodos, dinero } from '../carrito'
import { NombreCliente } from '../ElegirCliente'
import VerCatalogo from '../VerCatalogo'
import Pedido from '../Pedido'
import { Kpi } from './Dashboard.jsx'
import Cargando from '../Cargando'

const fecha = f => new Date(f).toLocaleDateString('es')
// Agrupa los movimientos (ya ordenados por fecha) por mes: [["Diciembre 2026", [...]], ...].
const porMes = movs => {
  const g = {}
  for (const m of movs) {
    const mes = new Date(m.fecha).toLocaleDateString('es', { month: 'long', year: 'numeric' }).replace(' de ', ' ')
    ;(g[mes[0].toUpperCase() + mes.slice(1)] ??= []).push(m)
  }
  return Object.entries(g)
}
const dias = f => Math.floor((Date.now() - new Date(f)) / 86400000)

// Fiados (supabase/fiados.sql) y abonos (supabase/abonos.sql): se van sumando repuestos y el
// cliente paga montos. La vista deudas da lo que debe cada uno; el detalle es su cuaderno de movimientos.
export default function PorCobrar() {
  const [deudas, setDeudas] = useState(null)
  const [movimientos, setMovimientos] = useState([])
  const [error, setError] = useState(null)
  const [apodo, setApodo] = useState({}) // { nombre: apodo }
  const [nuevoFiado, setNuevoFiado] = useState(false) // casi siempre fían a los mismos: la ventana va cerrada

  async function cargar() {
    const [d, f, a] = await Promise.all([
      supabase.from('deudas').select('*').order('debe', { ascending: false }),
      supabase.from('fiados').select('*').is('pagado_el', null),
      supabase.from('abonos').select('*'),
    ])
    const e = d.error ?? f.error ?? a.error
    if (e) return setError(e.message)
    // Los nombres de los repuestos están en productos.
    const codigos = [...new Set(f.data.map(x => x.codigo))]
    const p = codigos.length ? await supabase.from('productos').select('codigo,nombre').in('codigo', codigos) : { data: [] }
    const nombres = Object.fromEntries((p.data ?? []).map(x => [x.codigo, x.nombre]))
    setMovimientos([
      ...f.data.map(x => ({ id: 'f' + x.id, cliente: x.cliente, fecha: x.fecha, detalle: `${x.cantidad} × ${nombres[x.codigo] ?? x.codigo}`, codigo: x.codigo, cargo: x.cantidad * x.precio })),
      ...a.data.map(x => ({ id: 'a' + x.id, cliente: x.cliente, fecha: x.fecha, detalle: '💵 Abono', abono: Number(x.monto) })),
    ].sort((x, y) => new Date(x.fecha) - new Date(y.fecha)))
    setDeudas(d.data)
    setApodo(await apodos(supabase, d.data.map(x => x.cliente)))
  }

  useEffect(() => { cargar() }, [])

  async function fiar(cuando, cliente, lineas) {
    const { error } = await supabase.from('fiados').insert(lineas.map(l => ({ ...cuando, cliente: cliente.nombre, codigo: l.codigo, cantidad: l.cant, precio: l.precio })))
    if (error) return error.message
    cargar()
    setNuevoFiado(false)
    return null
  }

  // Suma un repuesto más a la cuenta del cliente (desde el catálogo, con su precio; nunca editable).
  async function fiarUno(cliente, p, descuento) {
    const [i] = agregarItem([], p, descuento)
    const { error } = await supabase.from('fiados').insert({ cliente, codigo: i.codigo, cantidad: 1, precio: i.precio })
    if (error) return setError(error.message)
    cargar()
  }

  async function abonar(cliente, monto) {
    const { error } = await supabase.from('abonos').insert({ cliente, monto })
    if (error) return setError(error.message)
    cargar()
  }

  if (!deudas) return error ? <p className="error">Error: {error}</p> : <Cargando />

  const total = deudas.reduce((s, d) => s + Number(d.debe), 0)
  const masAntigua = deudas.length ? Math.max(...deudas.map(d => dias(d.desde))) : 0

  return (
    <>
      <h2>Por cobrar</h2>
      {error && <p className="error">Error: {error}</p>}
      <div className="kpis">
        <Kpi titulo="Total por cobrar" valor={dinero(total)} tono="ambar" />
        <Kpi titulo="Clientes que deben" valor={deudas.length} />
        <Kpi titulo="Deuda más antigua" valor={`${masAntigua} días`} tono={masAntigua > 30 ? 'rojo' : ''} />
      </div>

      {nuevoFiado
        ? <div className="nuevo-fiado-abierto">
            <button className="cerrar-nuevo" onClick={() => setNuevoFiado(false)}>✕ Cerrar</button>
            <Pedido titulo="🧾 Nuevo fiado (cliente nuevo)" tipoPago="💳 Crédito (fiado)" boton="Guardar fiado" textoAgregar="Agregar al fiado" guardar={fiar} />
          </div>
        : <button className="ver-catalogo abrir-nuevo" onClick={() => setNuevoFiado(true)}>🧾 Nuevo fiado</button>}

      {deudas.length === 0 && <p className="aviso">Nadie debe nada.</p>}
      {deudas.map(d => {
        let saldo = 0
        return (
          <details key={d.cliente} className="tabla">
            <summary className="deudor">
              <NombreCliente nombre={d.cliente} apodo={apodo[d.cliente]} />
              <small>Fiado {dinero(d.fiado)} · abonó {dinero(d.abonado)} · desde {fecha(d.desde)}</small>
              <b>{dinero(d.debe)}</b>
            </summary>
            <div className="fiar-mas">
              <span>{d.repuestos} repuestos fiados</span>
              <b>Debe {dinero(d.debe)}</b>
              <VerCatalogo texto="➕ Agregar repuestos" textoAgregar={`Agregar a la cuenta de ${d.cliente}`}
                alAgregar={(p, descuento) => fiarUno(d.cliente, p, descuento)} />
            </div>
            <div className="scroll"><table>
              <thead><tr><th>Fecha</th><th>Detalle</th><th>Fiado</th><th>Abono</th><th>Debe</th></tr></thead>
              <tbody>
                {porMes(movimientos.filter(m => m.cliente === d.cliente)).map(([mes, movs]) => <Fragment key={mes}>
                  <tr className="fila-mes">
                    <td colSpan="2">📅 {mes}</td>
                    <td>{dinero(movs.reduce((s, m) => s + (m.cargo ?? 0), 0))}</td>
                    <td>{dinero(movs.reduce((s, m) => s + (m.abono ?? 0), 0))}</td>
                    <td></td>
                  </tr>
                  {movs.map(m => {
                  saldo += (m.cargo ?? 0) - (m.abono ?? 0)
                  return (
                    <tr key={m.id} className={m.abono ? 'fila-abono' : ''}>
                      <td>{fecha(m.fecha)}</td>
                      <td>{m.codigo && <code>{m.codigo}</code>} {m.detalle}</td>
                      <td>{m.cargo ? dinero(m.cargo) : ''}</td>
                      <td>{m.abono ? dinero(m.abono) : ''}</td>
                      <td><b>{dinero(saldo)}</b></td>
                    </tr>
                  )
                })}
                </Fragment>)}
              </tbody>
            </table></div>
            <Abonar debe={Number(d.debe)} alAbonar={monto => abonar(d.cliente, monto)} />
          </details>
        )
      })}
    </>
  )
}

// Anotar lo que el cliente pagó: un monto cualquiera o todo lo que debe.
function Abonar({ debe, alAbonar }) {
  const [monto, setMonto] = useState('')
  const n = Number(monto)
  const valido = n > 0 && n <= debe + 0.001

  function anotar(e) {
    e.preventDefault()
    if (!valido) return
    alAbonar(Math.round(n * 100) / 100)
    setMonto('')
  }

  return (
    <form className="pagar-todo" onSubmit={anotar}>
      <input type="number" min="0.01" max={debe} step="0.01" placeholder="Monto que pagó" value={monto} onChange={e => setMonto(e.target.value)} />
      <button className="mas abonar" disabled={!valido}>💵 Anotar abono</button>
      <button type="button" className="mas" onClick={() => confirm(`¿Pagó todo (${dinero(debe)})?`) && alAbonar(debe)}>Pagó todo · {dinero(debe)}</button>
    </form>
  )
}
