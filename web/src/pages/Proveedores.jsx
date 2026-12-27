import { useEffect, useState } from 'react'
import { abrirPdf, supabase, todas } from '../supabase'
import Cargando from '../Cargando'
import { fechaBonita, isoDia } from '../fechas'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const numero = c => `F# ${Number(c.numero.slice(-9))}`

// Facturas de los proveedores (las carga backend/compras_sri.py): qué falta pagar y cuánto se compró.
// Solo cuentan los proveedores de repuestos; los de oficina, supermercado o banco se apagan abajo.
export default function Proveedores() {
  const [proveedores, setProveedores] = useState(null)
  const [compras, setCompras] = useState(null)
  const [error, setError] = useState(null)
  const [mes, setMes] = useState(null) // cualquier día del mes elegido
  const [abierto, setAbierto] = useState(null) // ruc del proveedor que muestra sus facturas

  useEffect(() => {
    todas('proveedores_sri', 'ruc,nombre,repuestos', 'ruc').then(setProveedores, e => setError(e.message))
    todas('compras', 'clave,ruc,numero,fecha,total,vence,pagada', 'clave').then(setCompras, e => setError(e.message))
  }, [])

  if (error) return <p className="error">No se pudo leer: {error}</p>
  if (!proveedores || !compras) return <Cargando />
  if (compras.length === 0) return <p className="dash-nota">Todavía no hay facturas de proveedores cargadas.</p>

  const nombre = Object.fromEntries(proveedores.map(p => [p.ruc, p.nombre]))
  const deRepuestos = new Set(proveedores.filter(p => p.repuestos).map(p => p.ruc))
  const hoy = isoDia(new Date())
  const enUnaSemana = isoDia(new Date(Date.now() + 7 * 864e5))
  const porPagar = compras.filter(c => deRepuestos.has(c.ruc) && c.vence && !c.pagada).sort((a, b) => a.vence.localeCompare(b.vence))
  const suma = l => l.reduce((a, c) => a + Number(c.total), 0)
  const vencidas = porPagar.filter(c => c.vence < hoy)

  const ultima = compras.reduce((m, c) => c.fecha > m ? c.fecha : m, '')
  const elegido = mes ?? new Date(ultima + 'T12:00')
  const delMes = compras.filter(c => deRepuestos.has(c.ruc) && c.fecha.slice(0, 7) === isoDia(elegido).slice(0, 7))
  const porProveedor = Object.entries(Object.groupBy(delMes, c => c.ruc)).sort((a, b) => suma(b[1]) - suma(a[1]))
  const verPdf = clave => abrirPdf(clave).catch(e => setError(e.message))

  async function yaPague(c) {
    if (!confirm(`¿Ya pagaste ${dinero(Number(c.total))} a ${nombre[c.ruc]} (${numero(c)})?`)) return
    const { error } = await supabase.from('compras').update({ pagada: hoy }).eq('clave', c.clave)
    if (error) setError(error.message)
    else setCompras(compras.map(x => x.clave === c.clave ? { ...x, pagada: hoy } : x))
  }

  async function cambiarRepuestos(p) {
    const { error } = await supabase.from('proveedores_sri').update({ repuestos: !p.repuestos }).eq('ruc', p.ruc)
    if (error) setError(error.message)
    else setProveedores(proveedores.map(x => x.ruc === p.ruc ? { ...x, repuestos: !p.repuestos } : x))
  }

  return (
    <div className="dash proveedores">
      <header className="dash-cabeza"><h2>Proveedores</h2></header>

      <section className="dash-caja efectivo-arriba por-pagar">
        <span>Por pagar a proveedores</span>
        <b>{dinero(suma(porPagar))}</b>
        <small>{vencidas.length > 0 ? `⚠ Ya vencidas: ${vencidas.length} facturas, ${dinero(suma(vencidas))}.` : 'Ninguna vencida.'}
          {' '}Facturas cargadas hasta el {fechaBonita(ultima)}.</small>
      </section>

      <section className="dash-caja">
        <h3>Facturas a crédito que faltan pagar</h3>
        {porPagar.length === 0 ? <p className="dash-nota">No hay nada por pagar.</p> : (
          <table className="dash-tabla">
            <thead><tr><th>Proveedor</th><th>Factura</th><th>Hay que pagar hasta</th><th>Valor</th><th></th></tr></thead>
            <tbody>{porPagar.map(c => (
              <tr key={c.clave} className={c.vence < hoy ? 'vencida' : c.vence <= enUnaSemana ? 'pronto' : ''}>
                <td>{nombre[c.ruc]}</td>
                <td><button className="dash-link" onClick={() => verPdf(c.clave)}>📄 {numero(c)}</button></td>
                <td>{c.vence < hoy ? '⚠ Vencida: ' : c.vence <= enUnaSemana ? '⏰ Esta semana: ' : ''}{fechaBonita(c.vence)}</td>
                <td>{dinero(Number(c.total))}</td>
                <td><button className="dash-boton verde chico" onClick={() => yaPague(c)}>✓ Ya pagué</button></td>
              </tr>
            ))}</tbody>
          </table>
        )}
      </section>

      <section className="dash-caja">
        <div className="dash-periodo">
          <h3>Compras del mes</h3>
          <span className="dash-elegir">
            <button onClick={() => setMes(new Date(elegido.getFullYear(), elegido.getMonth() - 1, 1))} aria-label="Mes anterior">‹</button>
            <b>{elegido.toLocaleDateString('es', { month: 'long', year: 'numeric' })}</b>
            <button onClick={() => setMes(new Date(elegido.getFullYear(), elegido.getMonth() + 1, 1))} aria-label="Mes siguiente">›</button>
          </span>
        </div>
        {porProveedor.length === 0 ? <p className="dash-nota">No hay compras de repuestos este mes.</p> : (
          <table className="dash-tabla">
            <thead><tr><th>Proveedor</th><th>Facturas</th><th>Total</th></tr></thead>
            {porProveedor.map(([ruc, lista]) => (
              <tbody key={ruc}>
                <tr className="fila-tocable" onClick={() => setAbierto(abierto === ruc ? null : ruc)}>
                  <td><button className="dash-link">{abierto === ruc ? '▲' : '▼'} {nombre[ruc]}</button></td>
                  <td>{lista.length}</td><td>{dinero(suma(lista))}</td>
                </tr>
                {abierto === ruc && lista.sort((a, b) => a.fecha.localeCompare(b.fecha)).map(c => (
                  <tr key={c.clave} className="sub">
                    <td><button className="dash-link" onClick={() => verPdf(c.clave)}>📄 {numero(c)}</button> · {fechaBonita(c.fecha)}</td>
                    <td>{c.pagada ? '✓ Pagada' : c.vence ? `A crédito, hasta el ${fechaBonita(c.vence)}` : 'De contado'}</td>
                    <td>{dinero(Number(c.total))}</td>
                  </tr>
                ))}
              </tbody>
            ))}
            <tfoot><tr className="dash-total"><td colSpan="2">Total del mes</td><td>{dinero(suma(delMes))}</td></tr></tfoot>
          </table>
        )}
      </section>

      <details className="dash-caja dash-plegable">
        <summary>¿Cuáles son de repuestos?</summary>
        <p className="dash-nota">Los que no tienen visto (oficina, supermercado, banco...) no se cuentan en ninguna parte.</p>
        <ul className="lista-proveedores">
          {[...proveedores].sort((a, b) => a.nombre.localeCompare(b.nombre)).map(p => (
            <li key={p.ruc}><label><input type="checkbox" checked={p.repuestos} onChange={() => cambiarRepuestos(p)} /> {p.nombre}</label></li>
          ))}
        </ul>
      </details>
    </div>
  )
}
