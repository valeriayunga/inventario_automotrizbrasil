// Aviso grande cuando una búsqueda no encuentra nada: un camión averiado y letras rojas,
// para que se entienda de un vistazo (los papás ven poco).
export default function SinResultados({ titulo = '¡No se encontró nada!', ayuda }) {
  return (
    <div className="sin-resultados" role="status">
      <svg viewBox="0 0 220 120" aria-hidden="true">
        {/* humo */}
        <circle cx="62" cy="22" r="9" fill="#94a3b8" opacity=".5" />
        <circle cx="74" cy="12" r="11" fill="#94a3b8" opacity=".4" />
        <circle cx="90" cy="8" r="7" fill="#94a3b8" opacity=".3" />
        {/* carga y cabina, inclinadas por la llanta caída */}
        <g transform="rotate(6 110 80)">
          <rect x="20" y="38" width="110" height="50" rx="4" fill="#cbd5e1" stroke="#475569" strokeWidth="3" />
          <path d="M130 50 h38 l22 22 v16 h-60 z" fill="#e2e8f0" stroke="#475569" strokeWidth="3" />
          <path d="M140 56 h24 l14 14 h-38 z" fill="#bae6fd" stroke="#475569" strokeWidth="2" />
          <path d="M146 58 l8 10 M156 58 l-6 12" stroke="#475569" strokeWidth="1.5" />
          <circle cx="50" cy="92" r="13" fill="#334155" /><circle cx="50" cy="92" r="5" fill="#94a3b8" />
        </g>
        {/* llanta suelta rodando */}
        <circle cx="196" cy="104" r="12" fill="#334155" /><circle cx="196" cy="104" r="4.5" fill="#94a3b8" />
        <line x1="0" y1="116" x2="220" y2="116" stroke="#94a3b8" strokeWidth="3" />
        {/* señal de peligro */}
        <path d="M20 4 l14 26 h-28 z" fill="#dc2626" />
        <rect x="18.5" y="12" width="3" height="10" fill="#fff" /><rect x="18.5" y="24" width="3" height="3" fill="#fff" />
      </svg>
      <strong>{titulo}</strong>
      {ayuda && <span>{ayuda}</span>}
    </div>
  )
}
