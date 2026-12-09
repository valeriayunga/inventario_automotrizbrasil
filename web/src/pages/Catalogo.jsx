import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { alternarDescuento, cambiar, precio, tieneDescuento, total } from '../carrito'

const POR_PAGINA = 24
const dinero = n => '$' + Number(n).toFixed(2)
const GRUPOS = [['carro', 'Carro'], ['sistema', 'Sistema'], ['tipo', 'Tipo']]

// Etiquetas de un grupo: deGrupo(['carro:Scania', 'marca:Sabo'], 'carro') -> ['Scania'].
const deGrupo = (etiquetas, g) => etiquetas.filter(e => e.startsWith(g + ':')).map(e => e.slice(g.length + 1))

// "Mercedes (todos)" se muestra como "Mercedes" y sobra si ya salió un modelo (igual que en el celular).
// Logo de la marca en Supabase Storage (productos/logos/): "VW 17210" -> vw.webp.
const logoDe = carro => `${import.meta.env.VITE_SUPABASE_URL}/storage/v1/object/public/productos/logos/${carro.split(' ')[0].toLowerCase()}.webp`

function carrosDe(etiquetas) {
  const r = deGrupo(etiquetas, 'carro').map(c => c.replace(' (todos)', ''))
  return r.filter(c => !r.some(o => o.startsWith(c + ' ')))
}

export default function Catalogo() {
  const [texto, setTexto] = useState('')
  const [productos, setProductos] = useState([])
  const [hayMas, setHayMas] = useState(false)
  const [cargando, setCargando] = useState(false)
  const [error, setError] = useState(null)
  // Listas de filtros de Supabase (supabase/filtros.sql), las mismas que usa el celular.
  const [filtros, setFiltros] = useState([])
  const [elegidos, setElegidos] = useState({})
  // shortcut: el carrito guarda el precio del momento en que se agregó; si el precio cambia, vaciar y volver a agregar.
  const [carrito, setCarrito] = useState(() => JSON.parse(localStorage.getItem('carrito') ?? '[]'))

  // Se guarda en el navegador para no perderlo al ir al Dashboard o recargar.
  useEffect(() => localStorage.setItem('carrito', JSON.stringify(carrito)), [carrito])

  async function buscar(desde = 0) {
    setCargando(true)
    // Con texto se usa la misma función que el celular (supabase/buscar.sql): tolera errores y ordena por parecido.
    const columnas = 'codigo,nombre,descripcion,imagen_url,stock,precio_1,precio_3,etiquetas'
    let q = texto.trim()
      ? supabase.rpc('buscar_productos', { q: texto.trim() }).select(columnas)
      : supabase.from('productos').select(columnas).order('nombre')
    const etiquetas = Object.entries(elegidos).filter(([, v]) => v).map(([g, v]) => `"${g}:${v}"`)
    if (etiquetas.length) q = q.filter('etiquetas', 'cs', `{${etiquetas.join(',')}}`)
    const { data, error } = await q.range(desde, desde + POR_PAGINA - 1)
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
          <article key={p.codigo} className="card">
            <div className="card-img">
              {p.imagen_url
                ? <img src={p.imagen_url} alt={p.nombre} loading="lazy" />
                : <div className="sin-imagen">Sin imagen</div>}
              <Stock n={p.stock} />
            </div>
            <div className="card-body">
              <small>{p.codigo}</small>
              <h3>{p.nombre}</h3>
              <div className="etiquetas">
                {deGrupo(p.etiquetas, 'original').length > 0 && <span className="original">✓ Original</span>}
                {carrosDe(p.etiquetas).map(c => (
                  <span key={c} className="carro">
                    <img src={logoDe(c)} alt="" loading="lazy" onError={e => { e.currentTarget.style.display = 'none' }} />
                    {c}
                  </span>
                ))}
                {deGrupo(p.etiquetas, 'marca').map(m => <span key={m}>{m}</span>)}
              </div>
              {p.descripcion && (
                <details className="detalles">
                  <summary>Ver detalles</summary>
                  <p>{p.descripcion}</p>
                </details>
              )}
              <div className="precios">
                <span>Precio <b>{dinero(p.precio_1)}</b></span>
              </div>
              {tieneDescuento(p) && (
                <details className="ver-descuento">
                  <summary>Ver descuento</summary>
                  <b>{dinero(p.precio_3)}</b>
                </details>
              )}
              <button className="agregar" onClick={() => setCarrito(c => cambiar(c, p, 1))}
                aria-label={`Agregar ${p.nombre} al carrito`}>+ Agregar</button>
            </div>
          </article>
        ))}
      </div>
      {!cargando && productos.length === 0 && !error && <p className="aviso">No se encontraron repuestos.</p>}
      {cargando && <p className="aviso">Cargando…</p>}
      {hayMas && !cargando && <button className="mas" onClick={() => buscar(productos.length)}>Cargar más</button>}
    </section>
    <Carrito carrito={carrito} setCarrito={setCarrito} />
    </div>
  )
}

// Solo para ver precios y total: no factura ni guarda nada en Supabase.
function Carrito({ carrito, setCarrito }) {
  const unidades = carrito.reduce((s, i) => s + i.cant, 0)
  const [copiado, setCopiado] = useState(null)

  // Copia el código para pegarlo en el sistema de facturación con Ctrl+V.
  async function copiar(codigo) {
    await navigator.clipboard.writeText(codigo)
    setCopiado(codigo)
    setTimeout(() => setCopiado(c => c === codigo ? null : c), 1500)
  }

  return (
    <aside className={`carrito${carrito.length ? '' : ' vacio'}`}>
      <header>
        <h2>Carrito {unidades > 0 && <span className="contador">{unidades}</span>}</h2>
        {carrito.length > 0 && <button className="vaciar" onClick={() => setCarrito([])}>Vaciar</button>}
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
                <small>{dinero(precio(i))} c/u</small>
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
    </aside>
  )
}

export function Stock({ n }) {
  const [clase, etiqueta] = n <= 0 ? ['agotado', 'Agotado'] : n <= 3 ? ['bajo', `Stock bajo: ${n}`] : ['ok', `Stock: ${n}`]
  return <span className={`stock ${clase}`}>{etiqueta}</span>
}
