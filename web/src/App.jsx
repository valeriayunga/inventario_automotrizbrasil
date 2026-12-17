import { useEffect, useState } from 'react'
import { BrowserRouter, NavLink, Route, Routes } from 'react-router-dom'
import Catalogo from './pages/Catalogo.jsx'
import Dashboard from './pages/Dashboard.jsx'
import Login from './pages/Login.jsx'
import { supabase } from './supabase'
import PorCobrar from './pages/PorCobrar.jsx'
import Cotizaciones from './pages/Cotizaciones.jsx'
import Clientes from './pages/Clientes.jsx'
import Ubicacion from './pages/Ubicacion.jsx'
import Cargando from './Cargando'
import ColaImpresion from './ColaImpresion'

// Para agregar una página: crea el archivo en pages/, y suma una línea aquí y una ruta abajo.
const paginas = [
  { ruta: '/', nombre: 'Catálogo', icono: '📦' },
  { ruta: '/dashboard', nombre: 'Dashboard', icono: '📊' },
  { ruta: '/porcobrar', nombre: 'Por Cobrar', icono: '💵' },
  { ruta: '/cotizaciones', nombre: 'Cotizaciones', icono: '🧾' },
  { ruta: '/clientes', nombre: 'Clientes', icono: '👥' },
  { ruta: '/ubicacion', nombre: 'Ubicación', icono: '📍' },
]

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
        <Routes>
          <Route path="/" element={<Catalogo />} />
          <Route path="/dashboard" element={<Dashboard />} />
          <Route path="/PorCobrar" element={<PorCobrar />} />
          <Route path="/cotizaciones" element={<Cotizaciones />} />
          <Route path="/clientes" element={<Clientes />} />
          <Route path="/ubicacion" element={<Ubicacion />} />
        </Routes>
      </main>
      <ColaImpresion />
    </BrowserRouter>
  )
}
