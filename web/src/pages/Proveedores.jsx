import { useEffect, useState } from 'react'
import { abrirPdf, supabase, todas } from '../supabase'
import Cargando from '../Cargando'
import { agrupar } from '../agrupar'
import { fechaBonita, isoDia } from '../fechas'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const numero = c => `F# ${Number(c.numero.slice(-9))}`
const otroMes = (m, n) => isoDia(new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1 + n, 1)).slice(0, 7)
const mesBonito = m => { const t = new Date(m + '-15T12:00').toLocaleDateString('es', { month: 'long', year: 'numeric' }); return t[0].toUpperCase() + t.slice(1) }

// Facturas de los proveedores (las carga backend/compras_sri.py): qué falta pagar y cuánto se compró.
// Solo cuentan los proveedores de repuestos; los de oficina, supermercado o banco se apagan abajo.
export default function Proveedores() {
  const [proveedores, setProveedores] = useState(null)
  const [compras, setCompras] = useState(null)
  const [notas, setNotas] = useState(null) // notas de crédito: devoluciones que se restan de una factura
  const [error, setError] = useState(null)
  const [mes, setMes] = useState(null) // cualquier día del mes elegido
  const [mesPagar, setMesPagar] = useState(null) // "2027-01": mes de "faltan pagar" que se ve
  const [abierto, setAbierto] = useState(null) // ruc del proveedor que muestra sus facturas
  const [precios, setPrecios] = useState(null) // { detalle, equivalencias, productos } para Precios de compra

  useEffect(() => {
    todas('proveedores_sri', 'ruc,nombre,repuestos', 'ruc').then(setProveedores, e => setError(e.message))
    todas('compras', 'clave,ruc,numero,fecha,total,vence,pagada', 'clave').then(setCompras, e => setError(e.message))
    todas('notas_credito', 'clave,ruc,numero,fecha,total,factura,motivo', 'clave').then(setNotas, e => setError(e.message))
    Promise.all([todas('compras_detalle', 'clave,codigo_proveedor,costo', 'clave'), todas('equivalencias', 'ruc,codigo_proveedor,codigo', 'ruc'),
      todas('productos', 'codigo,nombre', 'codigo')])
      .then(([detalle, equivalencias, productos]) => setPrecios({ detalle, equivalencias, productos }), e => setError(e.message))
  }, [])

  if (error) return <p className="error">No se pudo leer: {error}</p>
  if (!proveedores || !compras || !notas) return <Cargando />
  if (compras.length === 0) return <p className="dash-nota">Todavía no hay facturas de proveedores cargadas.</p>

  const nombre = Object.fromEntries(proveedores.map(p => [p.ruc, p.nombre]))
  const deRepuestos = new Set(proveedores.filter(p => p.repuestos).map(p => p.ruc))
  const hoy = isoDia(new Date())
  const enUnaSemana = isoDia(new Date(Date.now() + 7 * 864e5))
  // lo que se devolvió (nota de crédito) se resta de su factura
  const devuelto = c => notas.filter(n => n.ruc === c.ruc && n.factura === c.numero).reduce((a, n) => a + Number(n.total), 0)
  const saldo = c => Math.max(Number(c.total) - devuelto(c), 0)
  const porPagar = compras.filter(c => deRepuestos.has(c.ruc) && c.vence && !c.pagada && saldo(c) > 0).sort((a, b) => a.vence.localeCompare(b.vence))
  const suma = l => l.reduce((a, c) => a + Number(c.total), 0)
  const sumaSaldo = l => l.reduce((a, c) => a + saldo(c), 0)
  const devoluciones = notas.filter(n => deRepuestos.has(n.ruc)).sort((a, b) => b.fecha.localeCompare(a.fecha))
  const vencidas = porPagar.filter(c => c.vence < hoy)
  // empieza en el primer mes con algo por pagar (así no se esconde nada vencido)
  const verPagar = mesPagar ?? porPagar[0]?.vence.slice(0, 7) ?? hoy.slice(0, 7)
  const delMesPagar = porPagar.filter(c => c.vence.startsWith(verPagar))

  const ultima = compras.reduce((m, c) => c.fecha > m ? c.fecha : m, '')
  const elegido = mes ?? new Date(ultima + 'T12:00')
  const delMes = compras.filter(c => deRepuestos.has(c.ruc) && c.fecha.slice(0, 7) === isoDia(elegido).slice(0, 7))
  const porProveedor = Object.entries(agrupar(delMes, c => c.ruc)).sort((a, b) => suma(b[1]) - suma(a[1]))
  const verPdf = clave => abrirPdf(clave).catch(e => setError(e.message))

  async function yaPague(c) {
    if (!confirm(`¿Ya pagaste ${dinero(saldo(c))} a ${nombre[c.ruc]} (${numero(c)})?`)) return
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
        <b>{dinero(sumaSaldo(porPagar))}</b>
        <small>{vencidas.length > 0 ? `⚠ Ya vencidas: ${vencidas.length} facturas, ${dinero(sumaSaldo(vencidas))}.` : 'Ninguna vencida.'}
          {' '}Facturas cargadas hasta el {fechaBonita(ultima)}.</small>
      </section>

      <section className="dash-caja">
        <div className="dash-periodo">
          <h3>Facturas a crédito que faltan pagar</h3>
          {porPagar.length > 0 && <span className="dash-elegir">
            <button onClick={() => setMesPagar(otroMes(verPagar, -1))} aria-label="Mes anterior">‹</button>
            <b>{mesBonito(verPagar)}</b>
            <button onClick={() => setMesPagar(otroMes(verPagar, 1))} aria-label="Mes siguiente">›</button>
          </span>}
        </div>
        {porPagar.length === 0 ? <p className="dash-nota">No hay nada por pagar.</p> : delMesPagar.length === 0 ? <p className="dash-nota">No hay nada que pagar en {mesBonito(verPagar).toLowerCase()}.</p> : (
          <table className="dash-tabla">
            <thead><tr><th>Proveedor</th><th>Factura</th><th>Hay que pagar hasta</th><th>Valor</th><th></th></tr></thead>
            {/* solo el mes elegido (el mes en que hay que pagar) */}
            {[delMesPagar].map(lista => (
              <tbody key={verPagar}>
                <tr className="mes-pagar"><td colSpan="3">Hay que pagar en {mesBonito(verPagar).toLowerCase()}</td><td colSpan="2">{dinero(sumaSaldo(lista))}</td></tr>
                {lista.map(c => (
                  <tr key={c.clave} className={c.vence < hoy ? 'vencida' : c.vence <= enUnaSemana ? 'pronto' : ''}>
                    <td>{nombre[c.ruc]}</td>
                    <td><button className="dash-link" onClick={() => verPdf(c.clave)}>📄 {numero(c)}</button></td>
                    <td>{c.vence < hoy ? '⚠ Vencida: ' : c.vence <= enUnaSemana ? '⏰ Esta semana: ' : ''}{fechaBonita(c.vence)}</td>
                    <td>{dinero(saldo(c))}{devuelto(c) > 0 && <small> (devolución −{dinero(devuelto(c))})</small>}</td>
                    <td><button className="dash-boton verde chico" onClick={() => yaPague(c)}>✓ Ya pagué</button></td>
                  </tr>
                ))}
              </tbody>
            ))}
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
                  <td><button className="dash-link">{abierto === ruc ? '▲' : '▼'} {nombre[ruc]}</button> <small>RUC {ruc}</small></td>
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
        <summary>Devoluciones (notas de crédito){devoluciones.length > 0 && ` · ${dinero(suma(devoluciones))}`}</summary>
        <p className="dash-nota">Cuando se devuelve un repuesto, el proveedor hace una nota de crédito: esa plata se resta de la factura.</p>
        {devoluciones.length === 0 ? <p className="dash-nota">No hay devoluciones.</p> : (
          <table className="dash-tabla">
            <thead><tr><th>Proveedor</th><th>Nota de crédito</th><th>Se resta de la factura</th><th>Motivo</th><th>Valor</th></tr></thead>
            <tbody>{devoluciones.map(n => (
              <tr key={n.clave}>
                <td>{nombre[n.ruc]}</td>
                <td><button className="dash-link" onClick={() => verPdf(n.clave)}>📄 {numero(n)}</button> · {fechaBonita(n.fecha)}</td>
                <td>F# {Number(n.factura.slice(-9))}{!compras.some(c => c.ruc === n.ruc && c.numero === n.factura) && <small> (de antes de lo cargado)</small>}</td>
                <td>{n.motivo}</td>
                <td>−{dinero(Number(n.total))}</td>
              </tr>
            ))}</tbody>
          </table>
        )}
      </details>

      {precios && <PreciosDeCompra {...precios} compras={compras} nombre={nombre} />}

      <details className="dash-caja dash-plegable">
        <summary>¿Cuáles son de repuestos?</summary>
        <p className="dash-nota">Los que no tienen visto (oficina, supermercado, banco...) no se cuentan en ninguna parte.</p>
        <ul className="lista-proveedores">
          {[...proveedores].sort((a, b) => a.nombre.localeCompare(b.nombre)).map(p => (
            <li key={p.ruc}><label><input type="checkbox" checked={p.repuestos} onChange={() => cambiarRepuestos(p)} /> {p.nombre} <small>RUC {p.ruc}</small></label></li>
          ))}
        </ul>
      </details>
    </div>
  )
}

// Cuánto costó cada repuesto (sin IVA) a cada proveedor: el último precio, si subió desde la compra
// anterior y quién lo vende más barato. Solo los códigos ya unidos en la tabla equivalencias.
function PreciosDeCompra({ detalle, equivalencias, productos, compras, nombre }) {
  const [buscar, setBuscar] = useState('')
  const deCompra = Object.fromEntries(compras.map(c => [c.clave, c]))
  const nuestro = Object.fromEntries(equivalencias.map(e => [`${e.ruc}|${e.codigo_proveedor}`, e.codigo]))
  const nombreDe = Object.fromEntries(productos.map(p => [p.codigo, p.nombre]))
  const lineas = detalle.map(d => ({ ...d, compra: deCompra[d.clave] })).filter(d => d.compra)
    .map(d => ({ ...d, codigo: nuestro[`${d.compra.ruc}|${d.codigo_proveedor}`] })).filter(d => d.codigo)
    .sort((a, b) => a.compra.fecha.localeCompare(b.compra.fecha))
  // por repuesto y proveedor: la última compra y la anterior
  const filas = []
  for (const [codigo, l] of Object.entries(agrupar(lineas, d => d.codigo))) {
    const porProveedor = Object.values(agrupar(l, d => d.compra.ruc)).map(x => ({ ultima: x.at(-1), antes: x.at(-2) }))
    const barato = porProveedor.length > 1 && Math.min(...porProveedor.map(x => Number(x.ultima.costo)))
    for (const x of porProveedor) filas.push({ codigo, ...x, barato: Number(x.ultima.costo) === barato })
  }
  const q = buscar.trim().toUpperCase()
  const vistas = filas.filter(f => !q || f.codigo.includes(q) || nombreDe[f.codigo]?.toUpperCase().includes(q))
    .sort((a, b) => a.codigo.localeCompare(b.codigo))

  return (
    <details className="dash-caja dash-plegable" open>
      <summary>Precio de compra de cada repuesto</summary>
      <input className="dash-buscar" type="search" value={buscar} onChange={e => setBuscar(e.target.value)} placeholder="Buscar por código o nombre" />
      {vistas.length === 0 ? <p className="dash-nota">No hay repuestos con precio de compra todavía.</p> : (
        <table className="dash-tabla">
          <thead><tr><th>Repuesto</th><th>Proveedor</th><th>Último precio (sin IVA)</th><th>Antes</th></tr></thead>
          <tbody>{vistas.map(f => {
            const subio = f.antes && Number(f.ultima.costo) > Number(f.antes.costo)
            return (
              <tr key={f.codigo + f.ultima.compra.ruc}>
                <td><b>{f.codigo}</b> {nombreDe[f.codigo]}</td>
                <td>{nombre[f.ultima.compra.ruc]}{f.barato && <span className="dash-barato"> ★ Más barato</span>}</td>
                <td>{dinero(Number(f.ultima.costo))} <small>{fechaBonita(f.ultima.compra.fecha)}</small></td>
                <td className={subio ? 'dash-subio' : ''}>{f.antes ? `${subio ? '▲ Subió · ' : ''}${dinero(Number(f.antes.costo))}` : '—'}</td>
              </tr>
            )
          })}</tbody>
        </table>
      )}
    </details>
  )
}
