// Bus andando y tirando humo (estilos en index.css, clases .bus) con un texto opcional debajo.
export default function Cargando({ texto = 'Cargando…' }) {
  const rueda = x => (
    <g className="bus__rueda">
      <circle cx={x} cy="54" r="9" fill="#2b2b33" />
      <circle cx={x} cy="54" r="4" fill="#c9c9d1" />
      <line x1={x - 7} y1="54" x2={x + 7} y2="54" stroke="#c9c9d1" strokeWidth="1.5" />
    </g>
  )
  return (
    <div className="cargando" role="status">
      <svg className="bus" viewBox="0 0 140 70" width="140" height="70" aria-hidden="true">
        <line className="bus__camino" x1="0" y1="66" x2="140" y2="66" />
        {[0, 1, 2].map(i => <circle key={i} className="bus__humo" cx="16" cy="48" r="4" style={{ animationDelay: `${i * 0.4}s` }} />)}
        <g className="bus__cuerpo">
          <rect x="18" y="46" width="8" height="4" rx="1" fill="#555" />
          <rect x="24" y="14" width="96" height="38" rx="7" fill="#5D3FD3" />
          {[30, 46, 62, 78].map(x => <rect key={x} x={x} y="20" width="13" height="12" rx="2" fill="#e8e3fb" />)}
          <rect x="96" y="20" width="18" height="16" rx="3" fill="#e8e3fb" />
          <rect x="24" y="39" width="96" height="3" fill="#fff" opacity=".5" />
          <circle cx="116" cy="46" r="2.5" fill="#ffd54a" />
        </g>
        {rueda(46)}
        {rueda(100)}
      </svg>
      <span>{texto}</span>
    </div>
  )
}
