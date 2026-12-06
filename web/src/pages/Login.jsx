import { useState } from 'react'
import { supabase } from '../supabase'

// Sin registro: las cuentas se crean a mano en el panel de Supabase.
export default function Login() {
  const [error, setError] = useState(null)
  const [entrando, setEntrando] = useState(false)

  async function entrar(e) {
    e.preventDefault()
    const datos = new FormData(e.target)
    setEntrando(true)
    const { error } = await supabase.auth.signInWithPassword({
      email: datos.get('email'),
      password: datos.get('password'),
    })
    setEntrando(false)
    if (error) setError(error.message === 'Invalid login credentials' ? 'Correo o contraseña incorrectos.' : error.message)
  }

  return (
    <form className="login" onSubmit={entrar}>
      <h1>Inventario</h1>
      <p>Ingresa con tu cuenta</p>
      <input name="email" type="email" placeholder="Correo" autoComplete="email" required aria-label="Correo" />
      <input name="password" type="password" placeholder="Contraseña" autoComplete="current-password" required aria-label="Contraseña" />
      {error && <p className="error">{error}</p>}
      <button className="mas" disabled={entrando}>{entrando ? 'Entrando…' : 'Entrar'}</button>
    </form>
  )
}
