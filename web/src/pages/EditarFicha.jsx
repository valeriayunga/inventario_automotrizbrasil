import { useState } from 'react'
import { aCaja, armarDescripcion, CLAVES, deCaja, leerDescripcion } from '../descripcion'
import { COLUMNAS, supabase } from '../supabase'
import { Descripcion } from './Ficha'

const MAX_FOTOS = 5

// Guarda en productos lo que la sesión puede cambiar (supabase/politicas.sql y fotos.sql):
// la descripción y las fotos (imagen_url = portada, fotos = las demás). Igual que el celular.
async function guardar(p, cambios) {
  const { data, error } = await supabase.from('productos').update(cambios).eq('codigo', p.codigo).select(COLUMNAS).single()
  if (error) throw error
  return data
}

// Achica la foto a 1024 px de ancho en JPEG (como el celular), para que pese ~60 KB y no ~3 MB.
async function achicar(archivo) {
  const img = await createImageBitmap(archivo)
  const escala = Math.min(1, 1024 / img.width)
  const lienzo = Object.assign(document.createElement('canvas'), { width: img.width * escala, height: img.height * escala })
  lienzo.getContext('2d').drawImage(img, 0, 0, lienzo.width, lienzo.height)
  return new Promise(r => lienzo.toBlob(r, 'image/jpeg', 0.75))
}

// Cada foto nueva con su propio nombre, así no reemplaza a otra.
async function subir(codigo, archivo) {
  const ruta = `${codigo}/${Date.now()}.jpg`
  const { error } = await supabase.storage.from('productos').upload(ruta, await achicar(archivo), { contentType: 'image/jpeg' })
  if (error) throw error
  return supabase.storage.from('productos').getPublicUrl(ruta).data.publicUrl
}

function Pie({ guardando, error, onCancelar, texto }) {
  return (
    <div className="editar-pie">
      {error && <p className="error">No se pudo guardar: {error}</p>}
      <button type="button" className="cancelar" onClick={onCancelar} disabled={guardando}>Cancelar</button>
      <button className="ficha-agregar" disabled={guardando}>{guardando ? 'Guardando…' : texto}</button>
    </div>
  )
}

// Fotos: ya subidas (texto con la URL) o nuevas sin subir (File). La primera es la portada.
export function EditarFotos({ p, onListo }) {
  const [fotos, setFotos] = useState([p.imagen_url, ...(p.fotos ?? [])].filter(Boolean))
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState(null)

  function agregar(e) {
    setFotos(f => [...f, ...e.target.files].slice(0, MAX_FOTOS))
    e.target.value = '' // para poder elegir la misma foto otra vez
  }

  async function enviar(e) {
    e.preventDefault()
    setGuardando(true)
    try {
      // shortcut: las fotos quitadas siguen en Storage (pesan ~60 KB); borrarlas si un día falta espacio.
      const urls = []
      for (const f of fotos) urls.push(typeof f === 'string' ? f : await subir(p.codigo, f))
      onListo(await guardar(p, { imagen_url: urls[0] ?? null, fotos: urls.slice(1) }))
    } catch (err) {
      setError(err.message)
      setGuardando(false)
    }
  }

  return (
    <form className="editar" onSubmit={enviar}>
      <h3>Fotos <small>{fotos.length} de {MAX_FOTOS}</small></h3>
      <div className="editar-fotos">
        {fotos.map((f, i) => (
          <div key={typeof f === 'string' ? f : `${f.name}-${f.lastModified}-${i}`} className={i === 0 ? 'portada' : ''}>
            <button type="button" className="foto" title="Hacer portada" disabled={guardando}
              onClick={() => setFotos(fs => [fs[i], ...fs.filter((_, j) => j !== i)])}>
              <img src={typeof f === 'string' ? f : URL.createObjectURL(f)} alt={`Foto ${i + 1}`} />
            </button>
            {i === 0 && <span className="etiqueta-portada">★ Portada</span>}
            <button type="button" className="quitar" aria-label={`Quitar foto ${i + 1}`} disabled={guardando}
              onClick={() => confirm('¿Quitar esta foto?') && setFotos(fs => fs.filter((_, j) => j !== i))}>✕</button>
          </div>
        ))}
        {fotos.length < MAX_FOTOS && (
          <label className="agregar-foto">
            <input type="file" accept="image/*" multiple onChange={agregar} disabled={guardando} />
            <span aria-hidden="true">📷</span>Agregar
          </label>
        )}
      </div>
      <p className="nota">
        {fotos.length >= MAX_FOTOS ? `Llegaste al máximo de ${MAX_FOTOS} fotos.`
          : 'Haz clic en una foto para hacerla portada ★ (la que sale en el catálogo).'}
      </p>
      <Pie guardando={guardando} error={error} onCancelar={() => onListo(null)} texto="Guardar fotos" />
    </form>
  )
}

// Descripción por partes: título y una caja por dato. La escrita a mano se edita como un solo texto.
export function EditarDescripcion({ p, onListo }) {
  const leida = p.descripcion ? leerDescripcion(p.descripcion) : null
  const [titulo, setTitulo] = useState(leida?.titulo ?? '')
  const [campos, setCampos] = useState(() => leida ? leida.datos.map(d => ({ clave: d.clave, texto: aCaja(d) }))
    : p.descripcion ? null : ['Qué es', 'Para', 'Ubicación'].map(clave => ({ clave, texto: '' })))
  const [libre, setLibre] = useState(campos === null ? p.descripcion : null)
  const [vistaPrevia, setVistaPrevia] = useState(false)
  const [guardando, setGuardando] = useState(false)
  const [error, setError] = useState(null)

  const texto = libre !== null ? libre.trim() : (() => {
    const datos = campos.map(c => deCaja(c.clave, c.texto))
    const hayDatos = armarDescripcion('', datos) !== ''
    return armarDescripcion(titulo.trim() || (hayDatos ? p.nombre : ''), datos)
  })()

  const usadas = new Set((campos ?? []).map(c => c.clave.split(' (')[0]))
  const cambiar = (i, t) => setCampos(cs => cs.map((c, j) => j === i ? { ...c, texto: t } : c))

  async function enviar(e) {
    e.preventDefault()
    setGuardando(true)
    try {
      onListo(await guardar(p, { descripcion: texto || null }))
    } catch (err) {
      setError(err.message)
      setGuardando(false)
    }
  }

  return (
    <form className="editar" onSubmit={enviar}>
      <h3>Descripción
        <button type="button" className="vista-previa" onClick={() => setVistaPrevia(v => !v)}>
          {vistaPrevia ? '✏️ Seguir editando' : '👁 Ver cómo queda'}
        </button>
      </h3>
      {vistaPrevia
        ? (texto ? <Descripcion texto={texto} /> : <p className="ficha-desc vacia">La descripción está vacía.</p>)
        : libre !== null
          ? <textarea className="caja" rows={8} value={libre} onChange={e => setLibre(e.target.value)} placeholder="Descripción, aplicación, ubicación…" />
          : <>
            <input className="caja titulo" value={titulo} onChange={e => setTitulo(e.target.value)} placeholder="Título. Ej. Retén de rueda delantera" aria-label="Título" />
            {campos.map((c, i) => (
              <div key={i} className={`editar-dato${c.clave === 'Dato útil' ? ' dato-util' : ''}`}>
                <div className="editar-dato-cabeza">
                  <b>{c.clave}</b>
                  <button type="button" aria-label={`Quitar ${c.clave}`} onClick={() => setCampos(cs => cs.filter((_, j) => j !== i))}>✕</button>
                </div>
                <textarea className="caja" rows={c.clave.startsWith('Medidas') ? 4 : Math.max(1, c.texto.split('\n').length)}
                  value={c.texto} onChange={e => cambiar(i, e.target.value)} placeholder={CLAVES[c.clave.split(' (')[0]] ?? ''} />
              </div>
            ))}
            <select className="agregar-dato" value="" onChange={e => e.target.value && setCampos(cs => [...cs, { clave: e.target.value, texto: '' }])}>
              <option value="">＋ Agregar dato…</option>
              {Object.keys(CLAVES).filter(k => !usadas.has(k)).map(k => <option key={k} value={k}>{k}</option>)}
            </select>
          </>}
      <Pie guardando={guardando} error={error} onCancelar={() => onListo(null)} texto="Guardar descripción" />
    </form>
  )
}
