import { useEffect, useState } from 'react'
import { useLocation } from 'react-router-dom'
import { COLUMNAS, supabase } from '../supabase'
import Ficha from './Ficha'
import SinResultados from '../SinResultados'
import { LADOS, LUGARES, juntar, separar, textoUbicacion } from '../ubicaciones'

const COLS = 'codigo,nombre,stock,ubicacion,imagen_url'

// Mapa del local: busca un repuesto y se pinta dónde está; o toca un lugar y ve qué hay ahí.
// Para guardar o cambiar la ubicación: con el repuesto elegido, toca el lugar, el nivel (y el lado), y Guardar.
export default function Ubicacion() {
  const [q, setQ] = useState('')
  const [resultados, setResultados] = useState([])
  const [buscado, setBuscado] = useState('') // texto con el que se trajeron los resultados
  const [producto, setProducto] = useState(null)
  const [lugar, setLugar] = useState(null) // id del lugar elegido en el mapa
  const [nivel, setNivel] = useState(null)
  const [lado, setLado] = useState(null) // F o A, solo en estantes con lados
  const [ficha, setFicha] = useState(null) // repuesto con la ficha abierta
  const [enLugar, setEnLugar] = useState(null) // repuestos del lugar tocado, sin repuesto elegido
  const [error, setError] = useState(null)
  const desdeFicha = useLocation().state // { verCodigo } al tocar "Ver en el mapa" en una ficha

  useEffect(() => {
    if (!desdeFicha?.verCodigo) return
    supabase.from('productos').select(COLS).eq('codigo', desdeFicha.verCodigo).single()
      .then(({ data, error }) => error ? setError(error.message) : elegir(data))
  }, [desdeFicha])

  useEffect(() => {
    if (!q.trim()) return setResultados([])
    let vigente = true // si se siguió escribiendo, la respuesta vieja no cuenta
    const t = setTimeout(() => supabase.rpc('buscar_productos', { q: q.trim() }).select(COLS).limit(12)
      .then(({ data, error }) => { if (!vigente) return; if (error) return setError(error.message); setResultados(data); setBuscado(q.trim()) }), 300)
    return () => { vigente = false; clearTimeout(t) }
  }, [q])

  useEffect(() => {
    if (producto || !lugar) return setEnLugar(null)
    supabase.from('productos').select(COLS).or(`ubicacion.eq.${lugar},ubicacion.like.${lugar}-*`).order('ubicacion').order('nombre').limit(500)
      .then(({ data, error }) => error ? setError(error.message) : setEnLugar(data))
  }, [producto, lugar])

  function elegir(p) {
    const s = separar(p.ubicacion)
    setProducto(p)
    setLugar(s.lugar?.id ?? null)
    setNivel(s.nivel)
    setLado(s.lado)
    setQ('')
  }

  // Tocar un repuesto abre su ficha (con todos los datos); desde ahí se puede cambiar su ubicación.
  async function abrirFicha(p) {
    const { data, error } = await supabase.from('productos').select(COLUMNAS).eq('codigo', p.codigo).single()
    if (error) return setError(error.message)
    setFicha(data)
  }

  async function guardar() {
    const ubicacion = juntar(lugar, nivel, lado)
    const { error } = await supabase.from('productos').update({ ubicacion }).eq('codigo', producto.codigo)
    if (error) return setError(error.message)
    setProducto({ ...producto, ubicacion })
  }

  const elegido = LUGARES.find(l => l.id === lugar)
  const nueva = elegido && (!elegido.niveles || (nivel && (!elegido.lados || lado))) ? juntar(lugar, nivel, lado) : null
  const tocar = id => { setLugar(id); setNivel(null); setLado(null) }

  return (
    <>
      <h2>Ubicación</h2>
      {error && <p className="error">Error: {error}</p>}
      <div className="ubic">
        <section>
          <input className="buscador" type="search" value={q} onChange={e => setQ(e.target.value)}
            placeholder="¿Qué repuesto buscas? Nombre o código…" aria-label="Buscar repuesto" />
          {q.trim() && buscado === q.trim() && resultados.length === 0 && <SinResultados titulo="¡No se encontró ese repuesto!" ayuda="Revisa cómo lo escribiste." />}
          {resultados.length > 0 && (
            <ul className="ubic-lista">
              {resultados.map(p => <Fila key={p.codigo} p={p} onClick={() => abrirFicha(p)} />)}
            </ul>
          )}
          <svg className="mapa" viewBox="0 0 100 106" role="group" aria-label="Mapa del local">
            <rect className="mapa-cuarto" x="60" y="0.5" width="38" height="10.5" rx="1" />
            <text className="mapa-nota" x="61" y="2.7">Cuarto del fondo</text>
            {LUGARES.map(l => {
              const vertical = l.h > l.w * 2 && l.corto.length > 2 // los números se leen derechos
              const cx = l.x + l.w / 2, cy = l.y + l.h / 2
              return (
                <g key={l.id} className={'mapa-lugar' + (l.id === lugar ? ' elegido' : '')} role="button" tabIndex={0}
                  aria-label={l.nombre} onClick={() => tocar(l.id)}
                  onKeyDown={e => e.key === 'Enter' && tocar(l.id)}>
                  <title>{l.nombre}</title>
                  <rect x={l.x} y={l.y} width={l.w} height={l.h} rx="0.8" />
                  <text x={cx} y={cy} transform={vertical ? `rotate(-90 ${cx} ${cy})` : undefined}>{l.corto}</text>
                </g>
              )
            })}
            <path className="mapa-pared" d="M32 105 V89 H95" />
            <text className="mapa-nota" x="63" y="95" textAnchor="middle">▲ Entrada</text>
          </svg>
        </section>

        <aside className="ubic-panel">
          {producto ? (
            <>
              <button className="ubic-cerrar" onClick={() => { setProducto(null); setLugar(null) }}>✕ Quitar</button>
              <strong>{producto.nombre}</strong>
              <span className="ubic-codigo">{producto.codigo} · Stock {producto.stock}</span>
              <p className={producto.ubicacion ? 'ubic-esta' : 'ubic-falta'}>
                {producto.ubicacion ? `📍 ${textoUbicacion(producto.ubicacion)}` : 'Todavía no tiene ubicación. Toca en el mapa dónde está.'}
              </p>
            </>
          ) : !elegido && <p className="nota-clientes">Busca un repuesto para ver dónde está, o toca un lugar del mapa para ver qué hay ahí.</p>}

          {elegido && <h3>{elegido.nombre}</h3>}
          {elegido?.palet && (
            <div className="palet" aria-label="Palet de madera">
              {elegido.id === 'PU' && <div className="palet-carga">{[1, 2, 3].map(i => <Pulmon key={i} />)}</div>}
              {elegido.id === 'HO' && <div className="palet-carga hojas">{[1, 2, 3].map(i => <Hoja key={i} />)}</div>}
              <div className="palet-tablas">{[1, 2, 3, 4, 5].map(i => <i key={i} />)}</div>
              <div className="palet-tacos">{[1, 2, 3].map(i => <i key={i} />)}</div>
            </div>
          )}
          {elegido?.niveles > 0 && (
            <>
            {elegido.lados && lado && <p className={'estante-vista ' + (lado === 'A' ? 'atras' : '')}>
              {lado === 'A' ? '🔄 Visto desde atrás (dando la vuelta)' : `👀 Visto de frente (${elegido.lados})`}</p>}
            <div className={['estante', elegido.id === 'MA' && 'madera', elegido.lados && lado === 'A' && 'atras'].filter(Boolean).join(' ')} aria-label="Niveles del estante">
              {Array.from({ length: elegido.niveles }, (_, i) => elegido.niveles - i).map(n => (
                <button key={n} className={n === nivel ? 'elegido' : ''} onClick={() => setNivel(n === nivel ? null : n)}>
                  {n === nivel && '📦 '}Nivel {n}{n === 1 && ' (abajo)'}
                </button>
              ))}
            </div>
            </>
          )}
          {elegido?.lados && (
            <div className="lados" aria-label="Lado del estante">
              {Object.entries(LADOS).map(([k, t]) => (
                <button key={k} className={k === lado ? 'elegido' : ''} onClick={() => setLado(k === lado ? null : k)}>
                  {t} ({k === 'F' ? elegido.lados : 'dando la vuelta'})
                </button>
              ))}
            </div>
          )}
          {producto && nueva && nueva !== producto.ubicacion && (
            <button className="ver-catalogo ubic-guardar" onClick={guardar}>Guardar aquí: {textoUbicacion(nueva)}</button>
          )}

          {/* La lista sale recién cuando ya se eligió el nivel (y el lado, si el estante tiene lados). */}
          {enLugar && !nueva && <p className="nota-clientes">Toca el nivel{elegido?.lados ? ' y si es frente o atrás' : ''} para ver qué repuestos hay.</p>}
          {enLugar && nueva && (() => {
            // Los guardados sin lado se muestran en los dos lados.
            const aqui = enLugar.filter(p => { const s = separar(p.ubicacion); return (!nivel || s.nivel === nivel) && (!lado || !s.lado || s.lado === lado) })
            return aqui.length === 0 ? <p className="nota-clientes">Todavía no hay repuestos guardados aquí.</p> : (
              <ul className="ubic-lista">{aqui.map(p => <Fila key={p.codigo} p={p} onClick={() => abrirFicha(p)} />)}</ul>
            )
          })()}
        </aside>
      </div>
      {ficha && <Ficha key={ficha.codigo} p={ficha} onCerrar={() => setFicha(null)} onVerPar={setFicha} onEditado={setFicha}
        textoAgregar="📍 Cambiar ubicación" onAgregar={() => { elegir(ficha); setFicha(null) }} />}
    </>
  )
}

// Dibujo de un pulmón de freno (dos tapas unidas por una abrazadera, con su varilla), para el palet de Pulmones.
function Pulmon() {
  return (
    <svg viewBox="0 0 60 56" aria-hidden="true">
      <rect x="27" y="0" width="6" height="12" rx="2" fill="#64748b" />
      <path d="M8 14 Q30 4 52 14 V26 H8 Z" fill="#1f2937" />
      <rect x="5" y="25" width="50" height="6" rx="3" fill="#9ca3af" />
      <path d="M8 30 H52 V40 Q30 54 8 40 Z" fill="#374151" />
      <circle cx="18" cy="38" r="2" fill="#9ca3af" /><circle cx="42" cy="38" r="2" fill="#9ca3af" />
    </svg>
  )
}

// Dibujo de una hoja de resorte (larga, un poco curva, con un ojo en cada punta), para el palet de Hojas.
function Hoja() {
  return (
    <svg viewBox="0 0 200 22" aria-hidden="true">
      <path d="M10 8 Q100 -2 190 8" fill="none" stroke="#475569" strokeWidth="5" />
      <path d="M30 13 Q100 5 170 13" fill="none" stroke="#64748b" strokeWidth="4" />
      <circle cx="9" cy="9" r="6" fill="none" stroke="#334155" strokeWidth="3" />
      <circle cx="191" cy="9" r="6" fill="none" stroke="#334155" strokeWidth="3" />
      <rect x="94" y="4" width="12" height="14" rx="2" fill="#94a3b8" />
    </svg>
  )
}

function Fila({ p, onClick }) {
  return (
    <li>
      <button onClick={onClick}>
        {p.imagen_url ? <img src={p.imagen_url} alt="" loading="lazy" /> : <span className="ubic-sin-foto" aria-hidden="true">📦</span>}
        <span>
          <span>{p.nombre}</span>
          <small>{p.codigo} · {p.ubicacion ? textoUbicacion(p.ubicacion) : 'sin ubicación'}</small>
        </span>
      </button>
    </li>
  )
}
