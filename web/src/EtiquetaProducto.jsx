import { cloneElement, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import JsBarcode from 'jsbarcode'
import { supabase } from './supabase'

// Etiquetas térmicas de 54 × 27 mm (igual que las plantillas de BarTender de la tienda):
// - Caja pequeña: 1 etiqueta con logo, nombre corto, código de barras y código.
// - Caja grande: 2 etiquetas: una con logo + código de barras, otra solo con el nombre.
// Aquí solo se ve cómo queda: "Mandar a la impresora" la pone en la lista de impresiones y el
// programa de la compu de la tienda (impresora/etiquetas.py) la imprime solo.
export default function EtiquetaProducto({ trabajo, onCerrar }) {
  const [tipo, setTipo] = useState(trabajo.tipo ?? 'pequena')
  const [texto, setTexto] = useState(trabajo.nombre)
  const [copias, setCopias] = useState(trabajo.copias ?? 1)
  const [estado, setEstado] = useState(null) // null | 'mandando' | 'listo' | mensaje de error
  const { codigo } = trabajo

  async function mandar() {
    setEstado('mandando')
    const { error } = await supabase.from('impresiones').insert({ tipo, codigo, nombre: texto.trim() || trabajo.nombre, copias })
    setEstado(error ? `No se pudo mandar: ${error.message}` : 'listo')
    // no se cierra: así se puede revisar lo editado y mandar más copias
    if (!error) setTimeout(() => setEstado(null), 2500)
  }

  const una = tipo === 'pequena'
    ? [<Etiqueta key="p"><Logo /><div className="ep-derecha"><Texto texto={texto} /><Barras codigo={codigo} /></div></Etiqueta>]
    : [<Etiqueta key="a"><Logo /><div className="ep-derecha"><Barras codigo={codigo} grande /></div></Etiqueta>,
       <Etiqueta key="b"><Texto texto={texto} centrado /></Etiqueta>]
  const todas = Array.from({ length: Math.max(1, copias) }, (_, i) => una.map(e => cloneElement(e, { key: `${i}${e.key}` })))

  return createPortal(
    <div className="documento-fondo">
      <div className="documento-barra ep-barra">
        <div className="tamano" role="group" aria-label="Plantilla">
          <button aria-pressed={tipo === 'pequena'} onClick={() => setTipo('pequena')}>Caja pequeña</button>
          <button aria-pressed={tipo === 'grande'} onClick={() => setTipo('grande')}>Caja grande (2)</button>
        </div>
        <label className="ep-nombre">Nombre
          <textarea rows="2" value={texto} onChange={e => setTexto(e.target.value)} />
        </label>
        <label className="ep-copias">Copias
          <input type="number" min="1" max="50" value={copias} onChange={e => setCopias(Math.min(50, Math.max(1, +e.target.value || 1)))} />
        </label>
        <button className="mas" onClick={mandar} disabled={estado === 'mandando'}>
          {estado === 'listo' ? '✓ Mandada a la impresora' : estado === 'mandando' ? 'Mandando…' : '🖨️ Mandar a la impresora'}
        </button>
        <button className="cerrar" onClick={onCerrar} aria-label="Cerrar">✕</button>
      </div>
      {estado?.startsWith('No se pudo') && <p className="error">{estado}</p>}
      <div className="ep-vista">{todas}</div>
    </div>,
    document.body,
  )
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
