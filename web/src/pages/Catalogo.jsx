import { useEffect, useRef, useState } from 'react'
import { COLUMNAS, supabase } from '../supabase'
import { aCotizacion, alternarDescuento, cambiar, dinero, precio, tieneDescuento, total } from '../carrito'
import { Etiquetas, Posicion } from '../etiquetas'
import Ficha from './Ficha'
import ElegirCliente from '../ElegirCliente'
import Cargando from '../Cargando'
import EtiquetaProducto from '../EtiquetaProducto'
import { nombreCorto } from '../nombreCorto'
import { textoUbicacion } from '../ubicaciones'
import { useLocation } from 'react-router-dom'
import SinResultados from '../SinResultados'

const POR_PAGINA = 24
const GRUPOS = [['carro', 'Carro'], ['sistema', 'Sistema'], ['tipo', 'Tipo']]

// alAgregar: cuando se abre desde una cotización o fiado (VerCatalogo.jsx), "Agregar" manda el repuesto
// allá en vez de al carrito, y el carrito no se muestra. textoAgregar: lo que dice ese botón.
export default function Catalogo({ alAgregar, textoAgregar }) {
  const [texto, setTexto] = useState('')
  const [productos, setProductos] = useState([])
  const [hayMas, setHayMas] = useState(false)
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState(null)
  // Listas de filtros de Supabase (supabase/filtros.sql), las mismas que usa el celular.
  const [filtros, setFiltros] = useState([])
  // Desde el Dashboard ("Ver en el catálogo") llegan los filtros ya elegidos.
  const delDashboard = useLocation().state?.filtros
  const [elegidos, setElegidos] = useState(() => (!alAgregar && delDashboard) || {})
  // El catálogo queda abierto aunque se cambie de página (App.jsx), así que también al volver del Dashboard.
  useEffect(() => { if (!alAgregar && delDashboard) setElegidos(delDashboard) }, [delDashboard, alAgregar])
  const [ficha, setFicha] = useState(null) // producto abierto en la ficha
  const [etiqueta, setEtiqueta] = useState(null) // producto con la etiqueta térmica abierta
  // shortcut: el carrito guarda el precio del momento en que se agregó; si el precio cambia, vaciar y volver a agregar.
  const [carrito, setCarrito] = useState(() => JSON.parse(localStorage.getItem('carrito') ?? '[]'))

  // Se guarda en el navegador para no perderlo al ir al Dashboard o recargar.
  useEffect(() => localStorage.setItem('carrito', JSON.stringify(carrito)), [carrito])

  // Solo vale la última búsqueda: la de "0" tarda más que la de "02442" y al llegar tarde la tapaba.
  const turno = useRef(0)
  async function buscar(desde = 0) {
    const mio = ++turno.current
    setCargando(true)
    // Con texto se usa la misma función que el celular (supabase/buscar.sql): tolera errores y ordena por parecido.
    let q = texto.trim()
      ? supabase.rpc('buscar_productos', { q: texto.trim() }).select(COLUMNAS)
      // Sin texto: primero los más vendidos (supabase/catalogo_orden.sql), y entre iguales por nombre.
      : supabase.from('productos_por_venta').select(COLUMNAS).order('vendidos', { ascending: false }).order('nombre').order('codigo')
    const etiquetas = Object.entries(elegidos).filter(([, v]) => v).map(([g, v]) => `"${g}:${v}"`)
    if (etiquetas.length) q = q.filter('etiquetas', 'cs', `{${etiquetas.join(',')}}`)
    const { data, error } = await q.range(desde, desde + POR_PAGINA - 1)
    if (mio !== turno.current) return
    setCargando(false)
    setError(error?.message ?? null)
    if (error) return
    setProductos(desde === 0 ? data : prev => [...prev, ...data])
    setHayMas(data.length === POR_PAGINA)
  }

  useEffect(() => {
    supabase.from('filtros').select('grupo,nombre').order('orden').then(({ data }) => setFiltros(data ?? []))
  }, [])

  // Busca 300 ms después de dejar de escribir o de cambiar un filtro.
  useEffect(() => {
    const t = setTimeout(() => buscar(0), 300)
    return () => clearTimeout(t)
  }, [texto, elegidos])

  return (
    <div className="catalogo">
    <section>
      <div className="barra-busqueda">
        <input className="buscador" type="search" placeholder="Buscar por nombre o código…"
          value={texto} onChange={e => setTexto(e.target.value)} autoFocus aria-label="Buscar repuesto" />
        <div className="filtros">
          {GRUPOS.map(([g, titulo]) => (
            <select key={g} value={elegidos[g] ?? ''} aria-label={`Filtrar por ${titulo}`}
              className={elegidos[g] ? 'activo' : ''}
              onChange={e => setElegidos(el => ({ ...el, [g]: e.target.value }))}>
              <option value="">{titulo}: todos</option>
              {filtros.filter(f => f.grupo === g).map(f => <option key={f.nombre}>{f.nombre}</option>)}
            </select>
          ))}
        </div>
      </div>
      {error && <p className="error">Error: {error}</p>}
      <div className="grid">
        {productos.map(p => (
          // Clic en cualquier parte de la tarjeta abre la ficha; el botón de la foto la abre con el teclado.
          <article key={p.codigo} className="card" onClick={() => setFicha(p)}>
            <button className="card-img" aria-label={`Ver ficha de ${p.nombre}`}>
              {p.imagen_url
                ? <img src={p.imagen_url} alt="" loading="lazy" />
                : <div className="sin-imagen">Sin imagen</div>}
              <Stock n={p.stock} />
              <span className="card-posicion"><Posicion nombre={p.nombre} /></span>
            </button>
            <div className="card-body">
              <small>{p.codigo}</small>
              <h3>{p.nombre}</h3>
              {p.ubicacion && <span className="ubicacion">📍 {textoUbicacion(p.ubicacion)}</span>}
              <Etiquetas etiquetas={p.etiquetas} />
              <div className="precios">
                <span>Precio <b>{dinero(p.precio_1)}</b> {p.precio_calculado && <span className="calculado" title="Sin precio en el sistema: costo + IVA 15% ÷ 0.85">calculado</span>}</span>
              </div>
              {tieneDescuento(p) && (
                <details className="ver-descuento" onClick={e => e.stopPropagation()}>
                  <summary>Ver descuento</summary>
                  <b>{dinero(p.precio_3)}</b>
                </details>
              )}
              <button className="agregar" onClick={e => { e.stopPropagation(); alAgregar ? alAgregar(p) : setCarrito(c => cambiar(c, p, 1)) }}
                aria-label={`Agregar ${p.nombre} al carrito`}>{textoAgregar ? `+ ${textoAgregar}` : '+ Agregar'}</button>
            </div>
          </article>
        ))}
      </div>
      {!cargando && productos.length === 0 && !error && <SinResultados titulo="¡No se encontró ese repuesto!" ayuda="Revisa cómo lo escribiste o quita los filtros de arriba." />}
      {cargando && <Cargando />}
      {hayMas && !cargando && <button className="mas" onClick={() => buscar(productos.length)}>Cargar más</button>}
    </section>
    {!alAgregar && <Carrito carrito={carrito} setCarrito={setCarrito} />}
    {etiqueta && <EtiquetaProducto trabajo={{ codigo: etiqueta.codigo, nombre: nombreCorto(etiqueta.nombre, etiqueta.etiquetas ?? []) }} onCerrar={() => setEtiqueta(null)} />}
    {ficha && <Ficha key={ficha.codigo} p={ficha} onCerrar={() => setFicha(null)} onVerPar={setFicha}
      onEditado={nuevo => { setFicha(nuevo); setProductos(ps => ps.map(x => x.codigo === nuevo.codigo ? nuevo : x)) }}
      textoAgregar={textoAgregar && `➕ ${textoAgregar}`}
      onEtiqueta={alAgregar ? undefined : () => { setEtiqueta(ficha); setFicha(null) }}
      onAgregar={descuento => alAgregar ? alAgregar(ficha, descuento) : setCarrito(c => cambiar(c, ficha, 1, descuento))} />}
    </div>
  )
}

// No factura ni toca el stock; solo se puede guardar como cotización para un cliente.
function Carrito({ carrito, setCarrito }) {
  const unidades = carrito.reduce((s, i) => s + i.cant, 0)
  const [copiado, setCopiado] = useState(null)
  const ref = useRef(null) // panel que se desliza desde la derecha; se cierra con ✕, Esc o clic afuera

  // Copia el código para pegarlo en el sistema de facturación con Ctrl+V.
  async function copiar(codigo) {
    await navigator.clipboard.writeText(codigo)
    setCopiado(codigo)
    setTimeout(() => setCopiado(c => c === codigo ? null : c), 1500)
  }

  return (
    <>
    {/* key={unidades}: el botón se vuelve a crear al cambiar la cantidad, así repite el saltito */}
    {carrito.length > 0 && (
      <button key={unidades} className="boton-carrito" onClick={() => ref.current.showModal()}
        aria-label={`Abrir carrito: ${unidades} unidades, total ${dinero(total(carrito))}`}>
        🛒 <span className="contador">{unidades}</span> · {dinero(total(carrito))}
      </button>
    )}
    <dialog ref={ref} className="carrito" onClick={e => e.target === ref.current && ref.current.close()}>
      <div className="carrito-contenido">
      <header>
        <h2>Carrito {unidades > 0 && <span className="contador">{unidades}</span>}</h2>
        {carrito.length > 0 && <button className="vaciar" onClick={() => setCarrito([])}>Vaciar</button>}
        <button className="cerrar" onClick={() => ref.current.close()} aria-label="Cerrar carrito">✕</button>
      </header>
      {carrito.length === 0
        ? <p className="aviso">Agrega repuestos con el botón “+ Agregar”.</p>
        : <ul>
          {carrito.map(i => (
            <li key={i.codigo} className={i.descuento && tieneDescuento(i) ? 'con-descuento' : ''}>
              <button className="codigo" onClick={() => copiar(i.codigo)} title="Copiar código"
                aria-label={`Copiar código ${i.codigo}`}>
                {copiado === i.codigo ? '¡Copiado!' : i.codigo}
              </button>
              <div className="item-info">
                <span>{i.nombre}</span>
                <small>{dinero(precio(i))} c/u{i.precio_calculado && <span className="calculado">calculado</span>}</small>
                {tieneDescuento(i) && (
                  <label className="aplicar">
                    <input type="checkbox" checked={!!i.descuento} onChange={() => setCarrito(c => alternarDescuento(c, i.codigo))} />
                    Aplicar descuento
                  </label>
                )}
              </div>
              <div className="cantidad">
                <button onClick={() => setCarrito(c => cambiar(c, i, -1))} aria-label={`Quitar uno de ${i.nombre}`}>−</button>
                <span>{i.cant}</span>
                <button onClick={() => setCarrito(c => cambiar(c, i, 1))} aria-label={`Sumar uno de ${i.nombre}`}>+</button>
              </div>
              <b>{dinero(precio(i) * i.cant)}</b>
            </li>
          ))}
        </ul>}
      <div className="total"><span>Total</span><b>{dinero(total(carrito))}</b></div>
      {carrito.length > 0 && <GuardarCotizacion carrito={carrito} />}
      </div>
    </dialog>
    </>
  )
}

function GuardarCotizacion({ carrito }) {
  const [cliente, setCliente] = useState(null)
  const [estado, setEstado] = useState(null) // null | 'guardando' | 'ok' | mensaje de error

  async function guardar(e) {
    e.preventDefault()
    if (!cliente) return setEstado('Primero elige el cliente.')
    setEstado('guardando')
    const { error } = await supabase.from('cotizaciones').insert(aCotizacion(cliente.nombre, carrito))
    setEstado(error ? error.message : 'ok')
    if (!error) setCliente(null)
  }

  return (
    <form className="guardar-cotizacion" onSubmit={guardar}>
      <ElegirCliente valor={cliente} alElegir={c => { setCliente(c); setEstado(null) }} />
      <button className="mas" disabled={estado === 'guardando'}>{estado === 'guardando' ? 'Guardando…' : '🧾 Guardar cotización'}</button>
      {estado === 'ok' && <p className="nota">✓ Guardada. La ves en la pestaña Cotizaciones.</p>}
      {estado && estado !== 'ok' && estado !== 'guardando' && <p className="nota error">{estado}</p>}
    </form>
  )
}

export function Stock({ n }) {
  const [clase, etiqueta] = n <= 0 ? ['agotado', 'Agotado'] : n <= 3 ? ['bajo', `Stock bajo: ${n}`] : ['ok', `Stock: ${n}`]
  return <span className={`stock ${clase}`}>{etiqueta}</span>
}
