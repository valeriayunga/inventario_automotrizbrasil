/* From Uiverse.io by dovatgabriel - https://uiverse.io/dovatgabriel/tidy-walrus-92
   MIT License, Copyright (c) dovatgabriel (Gabriel) */

// Tres puntitos girando (estilos en index.css, clases .three-body) con un texto opcional debajo.
export default function Cargando({ texto = 'Cargando…' }) {
  return (
    <div className="cargando" role="status">
      <div className="three-body" aria-hidden="true">
        <div className="three-body__dot" />
        <div className="three-body__dot" />
        <div className="three-body__dot" />
      </div>
      <span>{texto}</span>
    </div>
  )
}
