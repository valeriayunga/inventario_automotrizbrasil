import { Component, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { BrowserRouter, NavLink, useLocation } from 'react-router-dom'
import Catalogo from './pages/Catalogo.jsx'
import Dashboard from './pages/Dashboard.jsx'
import Login from './pages/Login.jsx'
import { supabase } from './supabase'
import PorCobrar from './pages/PorCobrar.jsx'
import Cotizaciones from './pages/Cotizaciones.jsx'
import Clientes from './pages/Clientes.jsx'
import Ubicacion from './pages/Ubicacion.jsx'
import Efectivo from './pages/Efectivo.jsx'
import Proveedores from './pages/Proveedores.jsx'
import Cargando from './Cargando'

// Para agregar una página: crea el archivo en pages/ y suma una línea aquí.
const paginas = [
  { ruta: '/', nombre: 'Catálogo', icono: '📦', Pagina: Catalogo },
  { ruta: '/clientes', nombre: 'Clientes y proveedores', icono: '👥', Pagina: Clientes },
  { ruta: '/dashboard', nombre: 'Dashboard', icono: '📊', Pagina: Dashboard },
  { ruta: '/efectivo', nombre: 'Efectivo', icono: '💰', Pagina: Efectivo },
  { ruta: '/proveedores', nombre: 'Proveedores', icono: '🚚', Pagina: Proveedores },
  { ruta: '/ubicacion', nombre: 'Ubicación', icono: '📍', Pagina: Ubicacion },
  { ruta: '/porcobrar', nombre: 'Por Cobrar', icono: '💵', Pagina: PorCobrar },
  { ruta: '/cotizaciones', nombre: 'Cotizaciones', icono: '🧾', Pagina: Cotizaciones },
]

// Las páginas ya abiertas no se borran al cambiar de pestaña: solo se esconden, así al volver
// sigue todo como estaba (búsqueda, filtros, ficha abierta, dónde se había bajado).
function Paginas() {
  const ruta = useLocation().pathname.toLowerCase()
  const [abiertas, setAbiertas] = useState([ruta])
  const bajado = useRef({}) // cuánto se bajó en cada página
  if (!abiertas.includes(ruta)) setAbiertas([...abiertas, ruta])
  useLayoutEffect(() => {
    window.scrollTo(0, bajado.current[ruta] ?? 0)
    const guardar = () => { bajado.current[ruta] = window.scrollY }
    window.addEventListener('scroll', guardar)
    return () => window.removeEventListener('scroll', guardar)
  }, [ruta])
  return paginas.filter(p => abiertas.includes(p.ruta)).map(({ ruta: r, Pagina }) => (
    <div key={r} hidden={r !== ruta}><Fallo><Pagina /></Fallo></div>
  ))
}

// Si una página falla, se avisa ahí mismo en vez de dejar todo en blanco (las demás siguen andando).
class Fallo extends Component {
  state = { error: null }
  static getDerivedStateFromError(error) { return { error } }
  render() {
    if (!this.state.error) return this.props.children
    return (
      <div className="error-pagina">
        <p>⚠ Esta página tuvo un problema y no se pudo mostrar.</p>
        <button onClick={() => location.reload()}>🔄 Volver a cargar</button>
        <small>{String(this.state.error.message ?? this.state.error)}</small>
      </div>
    )
  }
}

export default function App() {
  // undefined = todavía revisando si hay sesión guardada; null = sin sesión.
  const [sesion, setSesion] = useState(undefined)

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => setSesion(data.session))
    const { data } = supabase.auth.onAuthStateChange((_evento, s) => setSesion(s))
    return () => data.subscription.unsubscribe()
  }, [])

  if (sesion === undefined) return <Cargando />
  if (!sesion) return <Login />

  return (
    <BrowserRouter>
      <header className="topbar">
        <h1>Inventario</h1>
        <nav>
          {paginas.map(p => <NavLink key={p.ruta} to={p.ruta} end><span aria-hidden="true">{p.icono}</span>{p.nombre}</NavLink>)}
        </nav>
        <button className="salir" onClick={() => supabase.auth.signOut()}>Salir</button>
      </header>
      <main>
        <Paginas />
      </main>
    </BrowserRouter>
  )
}
