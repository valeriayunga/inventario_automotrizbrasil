import { BrowserRouter, NavLink, Route, Routes } from 'react-router-dom'
import Catalogo from './pages/Catalogo.jsx'
import Dashboard from './pages/Dashboard.jsx'

// Para agregar una página: crea el archivo en pages/, y suma una línea aquí y una ruta abajo.
const paginas = [
  { ruta: '/', nombre: 'Catálogo' },
  { ruta: '/dashboard', nombre: 'Dashboard' },
]

export default function App() {
  return (
    <BrowserRouter>
      <header className="topbar">
        <h1>Inventario</h1>
        <nav>
          {paginas.map(p => <NavLink key={p.ruta} to={p.ruta} end>{p.nombre}</NavLink>)}
        </nav>
      </header>
      <main>
        <Routes>
          <Route path="/" element={<Catalogo />} />
          <Route path="/dashboard" element={<Dashboard />} />
        </Routes>
      </main>
    </BrowserRouter>
  )
}
