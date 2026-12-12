import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { clientes, dinero, elegirCliente } from '../carrito'
import { Kpi } from './Dashboard.jsx'

const fecha = f => new Date(f).toLocaleDateString('es')
const dias = f => Math.floor((Date.now() - new Date(f)) / 86400000)

// Fiados de supabase/fiados.sql: la vista deudas da el total por cliente, la tabla fiados el detalle.
export default function PorCobrar() {
  const [deudas, setDeudas] = useState(null)
  const [fiados, setFiados] = useState([])
  const [nombres, setNombres] = useState({})
  const [error, setError] = useState(null)

  async function cargar() {
    const [d, f] = await Promise.all([
      supabase.from('deudas').select('*').order('debe', { ascending: false }),
      supabase.from('fiados').select('*').is('pagado_el', null).order('fecha'),
    ])
    if (d.error || f.error) return setError((d.error ?? f.error).message)
    // Los nombres de los repuestos están en productos.
    const codigos = [...new Set(f.data.map(x => x.codigo))]
    const p = codigos.length ? await supabase.from('productos').select('codigo,nombre').in('codigo', codigos) : { data: [] }
    setNombres(Object.fromEntries((p.data ?? []).map(x => [x.codigo, x.nombre])))
    setFiados(f.data)
    setDeudas(d.data)
  }

  useEffect(() => { cargar() }, [])

  async function pagar(ids, pregunta) {
    if (!confirm(pregunta)) return
    const { error } = await supabase.from('fiados').update({ pagado_el: new Date().toISOString() }).in('id', ids)
    if (error) return setError(error.message)
    cargar()
  }

  if (!deudas) return error ? <p className="error">Error: {error}</p> : <p className="aviso">Cargando…</p>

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

      <Anotar alGuardar={cargar} />

      {deudas.length === 0 && <p className="aviso">Nadie debe nada.</p>}
      {deudas.map(d => (
        <details key={d.cliente} className="tabla">
          <summary className="deudor">
            <span>{d.cliente}</span>
            <small>{d.repuestos} repuestos · desde {fecha(d.desde)}</small>
            <b>{dinero(d.debe)}</b>
          </summary>
          <div className="scroll"><table>
            <thead><tr><th>Fecha</th><th>Código</th><th>Repuesto</th><th>Cant.</th><th>Precio</th><th>Subtotal</th><th></th></tr></thead>
            <tbody>
              {fiados.filter(f => f.cliente === d.cliente).map(f => (
                <tr key={f.id}>
                  <td>{fecha(f.fecha)}</td><td>{f.codigo}</td><td>{nombres[f.codigo]}</td><td>{f.cantidad}</td>
                  <td>{dinero(f.precio)}</td><td><b>{dinero(f.cantidad * f.precio)}</b></td>
                  <td><button className="pagado" onClick={() => pagar([f.id], `¿${d.cliente} pagó ${f.codigo}?`)}>Pagado</button></td>
                </tr>
              ))}
            </tbody>
          </table></div>
          <div className="pagar-todo">
            <button className="mas" onClick={() => pagar(fiados.filter(f => f.cliente === d.cliente).map(f => f.id),
              `¿${d.cliente} pagó todo (${dinero(d.debe)})?`)}>Pagó todo · {dinero(d.debe)}</button>
          </div>
        </details>
      ))}
    </>
  )
}

function Anotar({ alGuardar }) {
  const [lista, setLista] = useState([])
  const [repuesto, setRepuesto] = useState(null)
  const [error, setError] = useState(null)
  useEffect(() => { clientes(supabase).then(setLista, e => setError(e.message)) }, [])
  const [guardando, setGuardando] = useState(false)

  const buscar = codigo => supabase.from('productos').select('codigo,nombre,precio_1').eq('codigo', codigo.trim()).maybeSingle()

  // Al salir del campo código: muestra el nombre y pone el precio 1 (se puede cambiar).
  async function alSalirDelCodigo(e) {
    const { data } = await buscar(e.target.value)
    setRepuesto(data)
    if (data) e.target.form.precio.value = data.precio_1
  }

  async function anotar(e) {
    e.preventDefault()
    const f = e.target
    const c = elegirCliente(lista, f.cliente.value)
    if (!c) return setError('Elige un cliente de la lista (por nombre o cédula).')
    // Se vuelve a buscar aquí: con Enter el campo código no alcanza a "salir".
    const { data } = await buscar(f.codigo.value)
    if (!data) return setError('Ese código no existe en el inventario.')
    setGuardando(true)
    const { error } = await supabase.from('fiados').insert({
      cliente: c.nombre,
      codigo: data.codigo,
      cantidad: Number(f.cantidad.value),
      precio: Number(f.precio.value),
    })
    setGuardando(false)
    if (error) return setError(error.message)
    setError(null)
    setRepuesto(null)
    f.reset()
    alGuardar()
  }

  return (
    <form className="anotar" onSubmit={anotar}>
      <label>Cliente
        <input name="cliente" list="clientes" required placeholder="Nombre o cédula" autoComplete="off" />
      </label>
      {/* Clientes del sistema (supabase/contactos.sql), con cédula y ciudad para no confundirlos. */}
      <datalist id="clientes">{lista.map(c => <option key={c.ruc} value={c.nombre} label={[c.ruc, c.ciudad].filter(Boolean).join(' · ')} />)}</datalist>
      <label>Código
        <input name="codigo" required onBlur={alSalirDelCodigo} autoComplete="off" />
      </label>
      <label>Cantidad
        <input name="cantidad" type="number" min="1" defaultValue="1" required />
      </label>
      <label>Precio c/u
        <input name="precio" type="number" min="0" step="0.01" required />
      </label>
      <button className="mas" disabled={guardando}>{guardando ? 'Anotando…' : 'Anotar fiado'}</button>
      {error ? <p className="nota error">{error}</p> : repuesto && <p className="nota">{repuesto.nombre}</p>}
    </form>
  )
}
