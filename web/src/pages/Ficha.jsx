import { useEffect, useRef, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { dinero, tieneDescuento } from '../carrito'
import { Etiquetas, Posicion, Icono } from '../etiquetas'
import { leerDescripcion } from '../descripcion'
import { EditarDescripcion, EditarFotos } from './EditarFicha'
import { busquedaPar, elegirPar, POSICIONES, posiciones } from '../posicion'
import { COLUMNAS, supabase } from '../supabase'
import { textoUbicacion } from '../ubicaciones'

// Ícono de impresora (Material Icons "print").
const IMPRESORA = 'M19 8H5c-1.66 0-3 1.34-3 3v6h4v4h12v-4h4v-6c0-1.66-1.34-3-3-3zm-3 11H8v-5h8v5zm3-7c-.55 0-1-.45-1-1s.45-1 1-1 1 .45 1 1-.45 1-1 1zm-1-9H6v4h12V3z'

// Ficha del producto encima del catálogo (igual que la del celular). Se cierra con ✕, Esc o clic afuera.
// onEtiqueta (opcional): abre la etiqueta térmica del repuesto (solo en el catálogo principal).
export default function Ficha({ p, onCerrar, onAgregar, onVerPar, onEditado, onEtiqueta, textoAgregar = '🛒 Agregar al carrito' }) {
  const ref = useRef(null)
  const ir = useNavigate()
  const [descuento, setDescuento] = useState(false)
  const [agregado, setAgregado] = useState(false)
  // Portada primero y después las demás (supabase/fotos.sql); se elige cuál ver en grande.
  const fotos = [p.imagen_url, ...(p.fotos ?? [])].filter(Boolean)
  const [vista, setVista] = useState(0)
  const [editando, setEditando] = useState(null) // null | 'fotos' | 'descripcion'

  // Al guardar se avisa al catálogo (que actualiza la tarjeta); al cancelar llega null.
  function alTerminar(nuevo) {
    if (nuevo) { onEditado(nuevo); setVista(0) }
    setEditando(null)
  }

  useEffect(() => { ref.current.showModal() }, [])

  // Pareja del repuesto (el posterior del delantero...): se busca con el nombre cambiado y se elige la del mismo carro.
  const [par, setPar] = useState(null)
  useEffect(() => {
    const q = busquedaPar(p.nombre)
    if (q) supabase.rpc('buscar_productos', { q }).select(COLUMNAS).limit(200)
      .then(({ data }) => setPar(elegirPar(p, data ?? [])))
  }, [p])

  const posPar = par && POSICIONES[posiciones(par.nombre)[0]]

  function agregar() {
    onAgregar(descuento)
    setAgregado(true)
    setTimeout(() => setAgregado(false), 1500)
  }

  const [claseStock, textoStock] = p.stock <= 0 ? ['agotado', '✕ Agotado']
    : p.stock <= 3 ? ['bajo', `⚠ ¡Últimas ${p.stock} unidades!`]
    : ['ok', `✓ Disponible · ${p.stock} unidades`]

  return (
    <dialog ref={ref} className="ficha" onClose={e => e.target === e.currentTarget && onCerrar()}
      onClick={e => e.target === ref.current && ref.current.close()}>
      <div className="ficha-contenido">
        <button className="cerrar" onClick={() => ref.current.close()} aria-label="Cerrar ficha">✕</button>
        {editando === 'fotos' && <EditarFotos p={p} onListo={alTerminar} />}
        {editando === 'descripcion' && <EditarDescripcion p={p} onListo={alTerminar} />}
        {!editando && <>
        <div className="ficha-arriba">
          <div>
            {fotos.length
              ? <img className="ficha-foto" src={fotos[vista]} alt={p.nombre} />
              : <div className="ficha-foto sin-imagen">Sin imagen</div>}
            {fotos.length > 1 && (
              <div className="miniaturas">
                {fotos.map((f, i) => (
                  <button key={f} className={i === vista ? 'activa' : ''} onClick={() => setVista(i)}
                    aria-label={`Ver foto ${i + 1} de ${fotos.length}`}>
                    <img src={f} alt="" />
                    {i === 0 && <span title="Portada">★</span>}
                  </button>
                ))}
              </div>
            )}
            <button className="editar-boton" onClick={() => setEditando('fotos')}>
              📷 {fotos.length ? 'Editar o agregar fotos' : 'Agregar fotos'}
            </button>
          </div>
          <div className="ficha-info">
            <small>Cód. {p.codigo}{p.cbarras && <> · Barras {p.cbarras}</>}</small>
            <div className="etiquetas"><Posicion nombre={p.nombre} /></div>
            <h2>{p.nombre}</h2>
            {/* Lleva a la página Ubicación con el repuesto marcado en el mapa (estante, nivel y lado). */}
            {p.ubicacion && (
              <button className="ficha-ubicacion" onClick={() => { ref.current.close(); ir('/ubicacion', { state: { verCodigo: p.codigo } }) }}>
                📍 {textoUbicacion(p.ubicacion)} <span>Ver en el mapa →</span>
              </button>
            )}
            <div className="copiar-fila">
              <Copiar texto={p.codigo} que="código" />
              <Copiar texto={p.nombre} que="nombre" />
            </div>
            <Etiquetas etiquetas={p.etiquetas} />
            {descuento && <s className="precio-antes">{dinero(p.precio_1)}</s>}
            <div className="precio-grande">
              {dinero(descuento ? p.precio_3 : p.precio_1)}
              {descuento && <span className="ahorras">Ahorras {dinero(p.precio_1 - p.precio_3)}</span>}
            </div>
            {/* Igual que en el carrito: solo los productos con precio 3 tienen descuento. */}
            {tieneDescuento(p) && (
              <label className="aplicar">
                <input type="checkbox" checked={descuento} onChange={e => setDescuento(e.target.checked)} />
                Aplicar descuento
              </label>
            )}
            <p className={`ficha-stock ${claseStock}`}>{textoStock}</p>
            <Minimo p={p} onEditado={onEditado} />
            {onEtiqueta && <button className="ficha-etiqueta" onClick={onEtiqueta}><Icono d={IMPRESORA} />Imprimir etiqueta</button>}
            <button className="ficha-agregar" onClick={agregar}>
              {agregado ? '✓ Agregado' : textoAgregar}
            </button>
            {par && (
              <button className="ver-par" onClick={() => onVerPar(par)}>
                <b><Icono d={posPar.icono} /> Ver el {posPar.texto.toLowerCase()} →</b>
                <span>{par.nombre}</span>
              </button>
            )}
          </div>
        </div>
        <h3 className="con-boton">Descripción
          <button className="editar-boton" onClick={() => setEditando('descripcion')}>✏️ {p.descripcion ? 'Editar' : 'Escribir'}</button>
        </h3>
        {p.descripcion
          ? <Descripcion texto={p.descripcion} />
          : <p className="ficha-desc vacia">Sin descripción todavía.</p>}
        </>}
      </div>
    </dialog>
  )
}

// Stock mínimo: cuántos quiere tener siempre el dueño (supabase/minimo.sql). Vacío = no avisa.
function Minimo({ p, onEditado }) {
  const [editando, setEditando] = useState(false)
  const [valor, setValor] = useState(p.stock_minimo ?? '')
  const [error, setError] = useState(null)
  async function guardar(e) {
    e.preventDefault()
    const n = valor === '' ? null : Number(valor)
    const { data, error } = await supabase.from('productos').update({ stock_minimo: n }).eq('codigo', p.codigo).select(COLUMNAS).single()
    if (error) return setError(error.message)
    onEditado(data)
    setEditando(false)
  }
  if (!editando) return (
    <p className="ficha-minimo">
      {p.stock_minimo ? <>Mínimo: <b>{p.stock_minimo}</b>{p.stock < p.stock_minimo && <span className="bajo-minimo"> · ⚠ Hay que pedir</span>}</> : 'Sin mínimo'}
      <button className="editar-boton" onClick={() => setEditando(true)}>✏️ {p.stock_minimo ? 'Cambiar' : 'Poner mínimo'}</button>
    </p>
  )
  return (
    <form className="ficha-minimo" onSubmit={guardar}>
      <label>Mínimo <input type="number" min="1" value={valor} onChange={e => setValor(e.target.value)} autoFocus aria-label="Stock mínimo" /></label>
      <button className="editar-boton">Guardar</button>
      <button type="button" className="editar-boton" onClick={() => setEditando(false)}>Cancelar</button>
      {error && <span className="error">{error}</span>}
    </form>
  )
}

// Copia al portapapeles (para pegar con Ctrl+V en la facturación o en WhatsApp).
function Copiar({ texto, que }) {
  const [listo, setListo] = useState(false)
  async function copiar() {
    await navigator.clipboard.writeText(texto)
    setListo(true)
    setTimeout(() => setListo(false), 1500)
  }
  return <button className="copiar" onClick={copiar}>{listo ? '✓ Copiado' : `📋 Copiar ${que}`}</button>
}

// Las descripciones en lista se muestran como tarjeta; las escritas a mano, tal cual.
export function Descripcion({ texto }) {
  const d = leerDescripcion(texto)
  if (!d) return <p className="ficha-desc">{texto}</p>
  return (
    <div className="ficha-desc tarjeta">
      <h4>{d.titulo}</h4>
      <dl>
        {d.datos.map(({ clave: k, valor: v, sub }, i) => (
          <div key={i} className={k === 'Dato útil' ? 'dato-util' : undefined}>
            <dt>{k}</dt>
            <dd>
              {v}
              {sub.length > 0 && <ul>{sub.map((s, j) => <li key={j}>{s}</li>)}</ul>}
            </dd>
          </div>
        ))}
      </dl>
    </div>
  )
}
