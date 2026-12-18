import { POSICIONES, posiciones, medida } from './posicion'

// Etiquetas que calcula Supabase a partir del nombre (supabase/filtros.sql): 'carro:Scania', 'marca:Sabo'...

// Nombres de un grupo: deGrupo(['carro:Scania', 'marca:Sabo'], 'carro') -> ['Scania'].
export const deGrupo = (etiquetas, g) => etiquetas.filter(e => e.startsWith(g + ':')).map(e => e.slice(g.length + 1))

// "Mercedes (todos)" se muestra como "Mercedes" y sobra si ya salió un modelo (igual que en el celular).
export function carrosDe(etiquetas) {
  const r = deGrupo(etiquetas, 'carro').map(c => c.replace(' (todos)', ''))
  return r.filter(c => !r.some(o => o.startsWith(c + ' ')))
}

// Logo de la marca en Supabase Storage (productos/logos/): "VW 17210" -> vw.webp.
const logoDe = carro => `${import.meta.env.VITE_SUPABASE_URL}/storage/v1/object/public/productos/logos/${carro.split(' ')[0].toLowerCase()}.webp`

// Marcas de repuestos con logo en Supabase Storage (productos/logos/marcas/, originales en la carpeta logos/marcas/ del proyecto).
// Las demás se ven solo con el nombre. Para sumar una: subir <nombre-en-minusculas-con-guiones>.webp y agregarla aquí.
const CON_LOGO = new Set([
  'bosch', 'cofap', 'controil', 'cosibo', 'dayco', 'dellarosa', 'dt-spare-parts', 'eaton',
  'elefante', 'elring', 'euroricambi', 'fag', 'fania', 'febi', 'gates', 'hcs',
  'hoken', 'ina', 'incodiesel', 'irma', 'knorr', 'kostal', 'koyo', 'ks',
  'luk', 'mahle', 'mecpar', 'meritor', 'mic', 'mwm', 'nakata', 'nsk',
  'ntn', 'okami', 'rei', 'reserplastic', 'robiel', 'sabo', 'sachs', 'sampa',
  'schadek', 'skf', 'stahl', 'tecfil', 'timken', 'tmv', 'topdiesel', 'trucktec',
  'trw', 'vannucci', 'wabco', 'zf', 'masiero', 'oe-germany', 'marilia',
])
const archivoMarca = m => m.toLowerCase().replace(/\s+/g, '-')

export function Etiquetas({ etiquetas }) {
  return (
    <div className="etiquetas">
      {deGrupo(etiquetas, 'original').length > 0 && <span className="original">✓ Original</span>}
      {carrosDe(etiquetas).map(c => (
        <span key={c} className="carro">
          <img src={logoDe(c)} alt="" loading="lazy" onError={e => { e.currentTarget.style.display = 'none' }} />
          {c}
        </span>
      ))}
      {deGrupo(etiquetas, 'marca').map(m => CON_LOGO.has(archivoMarca(m))
        ? <span key={m} className="marca-logo">
            <img src={`${import.meta.env.VITE_SUPABASE_URL}/storage/v1/object/public/productos/logos/marcas/${archivoMarca(m)}.webp`} alt="" loading="lazy" />
            {m}
          </span>
        : <span key={m}>{m}</span>)}
    </div>
  )
}

// "⬆ Delantero" / "⬇ Posterior"... sacado del nombre, para distinguir de un vistazo las parejas.
export function Posicion({ nombre }) {
  const m = medida(nombre)
  return <>
    {posiciones(nombre).map(k => (
      <span key={k} className={`posicion pos-${k}`}>{POSICIONES[k].flecha} {POSICIONES[k].texto}</span>
    ))}
    {m && <span className="posicion pos-med" title={m === 'STD' ? 'Medida estándar' : `Medida ${m} (motor rectificado)`}>↔︎ {m}</span>}
  </>
}
