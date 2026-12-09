import { useEffect, useRef, useState } from 'react'
import { dinero, tieneDescuento } from '../carrito'
import { carrosDe, deGrupo, Etiquetas } from '../etiquetas'

// Ficha del producto encima del catálogo (igual que la del celular). Se cierra con ✕, Esc o clic afuera.
export default function Ficha({ p, onCerrar, onAgregar }) {
  const ref = useRef(null)
  const [descuento, setDescuento] = useState(false)
  const [agregado, setAgregado] = useState(false)

  useEffect(() => { ref.current.showModal() }, [])

  function agregar() {
    onAgregar(descuento)
    setAgregado(true)
    setTimeout(() => setAgregado(false), 1500)
  }

  const [claseStock, textoStock] = p.stock <= 0 ? ['agotado', '✕ Agotado']
    : p.stock <= 3 ? ['bajo', `⚠ ¡Últimas ${p.stock} unidades!`]
    : ['ok', `✓ Disponible · ${p.stock} unidades`]

  const filas = [
    ['Código', p.codigo],
    ['Marca', deGrupo(p.etiquetas, 'marca').join(', ')],
    ['Compatible con', carrosDe(p.etiquetas).join(', ')],
    ['Sistema', deGrupo(p.etiquetas, 'sistema').join(', ')],
    ['Tipo de pieza', deGrupo(p.etiquetas, 'tipo').join(', ')],
    deGrupo(p.etiquetas, 'original').length > 0 && ['Original', 'Sí'],
  ].filter(f => f && f[1])

  return (
    <dialog ref={ref} className="ficha" onClose={onCerrar}
      onClick={e => e.target === ref.current && ref.current.close()}>
      <div className="ficha-contenido">
        <button className="cerrar" onClick={() => ref.current.close()} aria-label="Cerrar ficha">✕</button>
        <div className="ficha-arriba">
          {p.imagen_url
            ? <img className="ficha-foto" src={p.imagen_url} alt={p.nombre} />
            : <div className="ficha-foto sin-imagen">Sin imagen</div>}
          <div className="ficha-info">
            <small>Cód. {p.codigo}</small>
            <h2>{p.nombre}</h2>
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
            <button className="ficha-agregar" onClick={agregar}>
              {agregado ? '✓ Agregado al carrito' : '🛒 Agregar al carrito'}
            </button>
          </div>
        </div>
        <h3>Características</h3>
        <table className="caracteristicas">
          <tbody>{filas.map(([k, v]) => <tr key={k}><th>{k}</th><td>{v}</td></tr>)}</tbody>
        </table>
        <h3>Descripción</h3>
        <p className={p.descripcion ? 'ficha-desc' : 'ficha-desc vacia'}>
          {p.descripcion ?? 'Sin descripción. Se puede agregar desde el celular.'}
        </p>
      </div>
    </dialog>
  )
}
