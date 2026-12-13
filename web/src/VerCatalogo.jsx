import { useRef, useState } from 'react'
import Catalogo from './pages/Catalogo'

// Botón que abre el catálogo completo (tarjetas más pequeñas, filtros, ficha) en una ventana grande.
// Al tocar "Agregar" llama a alAgregar(producto, descuento) y la ventana se cierra.
export default function VerCatalogo({ alAgregar, texto = '📚 Ver catálogo', textoAgregar = 'Agregar' }) {
  const ref = useRef()
  const [abierto, setAbierto] = useState(false) // el catálogo solo carga mientras la ventana está abierta
  // En React el "close" de la ficha (ventana dentro de esta) también llega aquí: solo cuenta el de esta ventana.

  function agregar(p, descuento) {
    alAgregar(p, descuento)
    ref.current.close()
  }

  return (
    <>
      <button type="button" className="ver-catalogo" onClick={() => { setAbierto(true); ref.current.showModal() }}>{texto}</button>
      {/* Clic afuera (en el fondo oscuro) cierra; el contenido llena la ventana para que un clic adentro no cuente como afuera. */}
      <dialog ref={ref} className="catalogo-dialogo" onClose={e => e.target === e.currentTarget && setAbierto(false)}
        onClick={e => e.target === ref.current && ref.current.close()}>
        <div className="catalogo-dialogo-contenido">
        <header>
          <h2>📚 Catálogo</h2>
          <span>Toca “{textoAgregar}” en el repuesto que quieras</span>
          <button type="button" className="mas" onClick={() => ref.current.close()}>Cerrar</button>
        </header>
        {abierto && <Catalogo alAgregar={agregar} textoAgregar={textoAgregar} />}
        </div>
      </dialog>
    </>
  )
}
