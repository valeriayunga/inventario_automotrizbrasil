import { useEffect, useState } from 'react'
import { supabase } from './supabase'
import { agregarItem, dinero, totalItems } from './carrito'
import ElegirCliente from './ElegirCliente'
import VerCatalogo from './VerCatalogo'

const hoy = () => new Date().toLocaleDateString('en-CA') // AAAA-MM-DD en la hora local

// Ventana tipo "Ventas" del sistema de facturación: fecha, cliente (y tipo de pago) arriba,
// repuestos en celdas y total abajo. guardar(cuando, cliente, lineas) devuelve un error o null.
export default function Pedido({ titulo, tipoPago, boton, textoAgregar, guardar: guardarEn }) {
  const [fecha, setFecha] = useState(hoy)
  const [cliente, setCliente] = useState(null)
  const [lineas, setLineas] = useState([])
  const [q, setQ] = useState('')
  const [resultados, setResultados] = useState([])
  const [error, setError] = useState(null)
  const [guardando, setGuardando] = useState(false)

  // Busca mientras escribe (nombre, código o código de barras), con la misma función del catálogo.
  useEffect(() => {
    const t = q.trim()
    if (t.length < 2) return setResultados([])
    let vigente = true
    const espera = setTimeout(async () => {
      const { data } = await supabase.rpc('buscar_productos', { q: t }).select('codigo,nombre,stock,precio_1,cbarras,precio_calculado').limit(8)
      if (vigente) setResultados(data ?? [])
    }, 250)
    return () => { vigente = false; clearTimeout(espera) }
  }, [q])

  function agregar(p, descuento = false) {
    setLineas(l => agregarItem(l, p, descuento))
    setQ('')
    setResultados([])
    setError(null)
  }

  // Enter (o la maquinita de código de barras): agrega si el código coincide o si hay un solo resultado.
  function alPresionar(e) {
    if (e.key !== 'Enter') return
    e.preventDefault()
    const t = q.trim()
    const p = resultados.find(r => r.codigo === t || r.cbarras === t) ?? (resultados.length === 1 ? resultados[0] : null)
    if (p) agregar(p)
  }

  // Solo la cantidad se puede cambiar; el precio es el del producto.
  const cambiarCant = (i, cant) => setLineas(l => l.map((x, j) => j === i ? { ...x, cant } : x))

  async function guardar() {
    if (!cliente) return setError('Primero elige el cliente.')
    if (!lineas.length) return setError('Agrega al menos un repuesto.')
    if (lineas.some(l => !(Number.isInteger(l.cant) && l.cant > 0))) return setError('Revisa las cantidades.')
    setGuardando(true)
    // Hoy: la hora exacta. Otro día: el mediodía de ese día, para que no cambie de fecha por la zona horaria.
    const cuando = fecha === hoy() ? {} : { fecha: new Date(`${fecha}T12:00`).toISOString() }
    const error = await guardarEn(cuando, cliente, lineas)
    setGuardando(false)
    if (error) return setError(error)
    setError(null)
    setCliente(null)
    setLineas([])
    setFecha(hoy())
  }

  return (
    <section className="pedido">
      <h3>{titulo}</h3>
      <div className="pedido-cabecera">
        <label>Fecha
          <input type="date" value={fecha} max={hoy()} onChange={e => setFecha(e.target.value || hoy())} />
        </label>
        <div className="anotar-cliente"><span>Cliente</span><ElegirCliente valor={cliente} alElegir={c => { setCliente(c); setError(null) }} /></div>
        {tipoPago && <label>Tipo de pago<span className="tipo-pago">{tipoPago}</span></label>}
      </div>

      <div className="pedido-buscar">
        <div className="pedido-buscar-fila">
        <input type="search" value={q} onChange={e => setQ(e.target.value)} onKeyDown={alPresionar}
          placeholder="🔍 Agregar repuesto: nombre, código o código de barras…" autoComplete="off" />
          <VerCatalogo alAgregar={agregar} textoAgregar={cliente ? `${textoAgregar} de ${cliente.nombre}` : textoAgregar} />
        </div>
        {resultados.length > 0 && (
          <div className="pedido-resultados">
            {resultados.map(p => (
              <button type="button" key={p.codigo} onClick={() => agregar(p)}>
                <code>{p.codigo}</code><span>{p.nombre}</span><small>Stock {p.stock}</small><b>{dinero(p.precio_1)}{p.precio_calculado && <span className="calculado" title="Sin precio en el sistema: costo + IVA 15% ÷ 0.85">calculado</span>}</b>
              </button>
            ))}
          </div>
        )}
      </div>

      <div className="scroll"><table className="pedido-lineas">
        <thead><tr><th>Código</th><th>Repuesto</th><th>Cant.</th><th>Precio c/u</th><th>Subtotal</th><th></th></tr></thead>
        <tbody>
          {lineas.length === 0 && <tr><td colSpan="6" className="vacio">Todavía no hay repuestos. Búscalos arriba.</td></tr>}
          {lineas.map((l, i) => (
            <tr key={l.codigo}>
              <td><code>{l.codigo}</code></td>
              <td>{l.nombre}</td>
              <td><input type="number" min="1" step="1" value={l.cant} onChange={e => cambiarCant(i, Number(e.target.value))} /></td>
              <td>{dinero(l.precio)}{l.calculado && <span className="calculado" title="Sin precio en el sistema: costo + IVA 15% ÷ 0.85">calculado</span>}</td>
              <td><b>{dinero(l.cant * l.precio)}</b></td>
              <td><button type="button" className="quitar" onClick={() => setLineas(ls => ls.filter((_, j) => j !== i))} aria-label={`Quitar ${l.codigo}`}>✕</button></td>
            </tr>
          ))}
        </tbody>
      </table></div>

      <div className="pedido-pie">
        {error && <p className="nota error">{error}</p>}
        <span>Total <b>{dinero(totalItems(lineas))}</b></span>
        <button type="button" className="mas" disabled={guardando} onClick={guardar}>{guardando ? 'Guardando…' : boton}</button>
      </div>
    </section>
  )
}
