import { cloneElement, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import JsBarcode from 'jsbarcode'

// Etiquetas térmicas de 54 × 27 mm (igual que las plantillas de BarTender de la tienda):
// - Caja pequeña: 1 etiqueta con logo, nombre corto, código de barras y código.
// - Caja grande: 2 etiquetas: una con logo + código de barras, otra solo con el nombre.
// Al imprimir cada etiqueta sale en su propia hoja de 54 × 27 mm.
export default function EtiquetaProducto({ trabajo, onCerrar, onImpreso }) {
  const [tipo, setTipo] = useState(trabajo.tipo ?? 'pequena')
  const [texto, setTexto] = useState(trabajo.nombre)
  const [copias, setCopias] = useState(trabajo.copias ?? 1)
  // Giro de la impresión (0, 90, 180 o 270): algunos drivers voltean la etiqueta. Se recuerda en esta compu.
  const [giro, setGiro] = useState(() => +localStorage.getItem('giroEtiqueta') || 0)
  const girar = () => setGiro(g => { const n = (g + 90) % 360; localStorage.setItem('giroEtiqueta', n); return n })
  const { codigo } = trabajo

  const una = tipo === 'pequena'
    ? [<Etiqueta key="p"><Logo /><div className="ep-derecha"><Texto texto={texto} /><Barras codigo={codigo} /></div></Etiqueta>]
    : [<Etiqueta key="a"><Logo /><div className="ep-derecha"><Barras codigo={codigo} grande /></div></Etiqueta>,
       <Etiqueta key="b"><Texto texto={texto} centrado /></Etiqueta>]
  const todas = Array.from({ length: Math.max(1, copias) }, (_, i) => una.map(e => cloneElement(e, { key: `${i}${e.key}` })))

  return createPortal(
    <div className="documento-fondo">
      {/* Mientras esté abierta, la hoja de impresión es del tamaño de la etiqueta. */}
      <style>{`@media print { @page { size: ${giro % 180 ? '27mm 54mm' : '54mm 27mm'}; margin: 0; } ${GIROS[giro]} }`}</style>
      <div className="documento-barra">
        <div className="tamano" role="group" aria-label="Plantilla">
          <button aria-pressed={tipo === 'pequena'} onClick={() => setTipo('pequena')}>Caja pequeña</button>
          <button aria-pressed={tipo === 'grande'} onClick={() => setTipo('grande')}>Caja grande (2)</button>
        </div>
        <label className="etiqueta-destino">Nombre
          <input value={texto} onChange={e => setTexto(e.target.value)} />
        </label>
        <label className="ep-copias">Copias
          <input type="number" min="1" max="50" value={copias} onChange={e => setCopias(Math.min(50, Math.max(1, +e.target.value || 1)))} />
        </label>
        <button className="ep-girar" onClick={girar} title="Si sale torcida en la impresora">🔄 Girar{giro ? ` (${giro}°)` : ''}</button>
        <button className="mas" onClick={() => { window.print(); onImpreso?.() }}>🖨️ Imprimir</button>
        <button className="cerrar" onClick={onCerrar} aria-label="Cerrar">✕</button>
      </div>
      <div className="ep-vista">{todas}</div>
    </div>,
    document.body,
  )
}

// Cómo se gira cada etiqueta al imprimir; con 90 y 270 la hoja queda parada (27 × 54 mm).
const GIROS = {
  0: '',
  90: '.ep-vista { width: 27mm; } .ep { margin-bottom: 27mm; transform-origin: top left; transform: translateX(27mm) rotate(90deg); }',
  180: '.ep { transform: rotate(180deg); }',
  270: '.ep-vista { width: 27mm; } .ep { margin-bottom: 27mm; transform-origin: top left; transform: translateY(54mm) rotate(-90deg); }',
}

const Etiqueta = ({ children }) => <div className="ep">{children}</div>
const Logo = () => <img className="ep-logo" src="/logo-vertical.png" alt="Automotriz Brasil" />

function Barras({ codigo, grande }) {
  const ref = useRef(null)
  useEffect(() => {
    JsBarcode(ref.current, codigo, { format: 'CODE128', displayValue: false, margin: 0, height: 40, width: 2 })
  }, [codigo])
  return (
    <div className={grande ? 'ep-barras grande' : 'ep-barras'}>
      <svg ref={ref} preserveAspectRatio="none" />
      <b>{codigo}</b>
    </div>
  )
}

// Achica la letra hasta que el nombre entre en su espacio.
function Texto({ texto, centrado }) {
  const ref = useRef(null)
  useLayoutEffect(() => {
    const el = ref.current
    const ajustar = () => {
      let px = centrado ? 30 : 24
      el.style.fontSize = `${px}px`
      while (px > 6 && (el.scrollHeight > el.clientHeight || el.scrollWidth > el.clientWidth)) el.style.fontSize = `${--px}px`
    }
    ajustar()
    // El espacio cambia cuando termina de cargar el logo: se vuelve a ajustar.
    const o = new ResizeObserver(ajustar)
    o.observe(el)
    return () => o.disconnect()
  }, [texto, centrado])
  return <p ref={ref} className={centrado ? 'ep-texto centrado' : 'ep-texto'}>{texto}</p>
}
