import { useEffect, useState } from 'react'
import { supabase } from '../supabase'
import { Stock } from './Catalogo.jsx'
import Cargando from '../Cargando'

const dinero = n => '$' + n.toLocaleString('es', { minimumFractionDigits: 2, maximumFractionDigits: 2 })

// Supabase devuelve máximo 1000 filas por consulta, así que se piden por bloques.
async function todosLosProductos() {
  const filas = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await supabase.from('productos')
      .select('codigo,nombre,stock,costo_promedio,precio_1,precio_3')
      .order('codigo').range(desde, desde + 999)
    if (error) throw error
    filas.push(...data)
    if (data.length < 1000) return filas
  }
}

export default function Dashboard() {
  const [productos, setProductos] = useState(null)
  const [error, setError] = useState(null)
  const [vendidos, setVendidos] = useState([])

  useEffect(() => {
    todosLosProductos().then(setProductos, e => setError(e.message))
    // Vista de supabase/ventas.sql: ventas deducidas de las bajas de stock al cargar el Excel.
    supabase.from('mas_vendidos').select('*').order('vendidos', { ascending: false }).limit(20)
      .then(({ data }) => setVendidos(data ?? []))
  }, [])

  if (error) return <p className="error">Error: {error}</p>
  if (!productos) return <Cargando />

  const conStock = productos.filter(p => p.stock > 0)
  const valor = p => p.stock * p.costo_promedio
  const valorCosto = conStock.reduce((s, p) => s + valor(p), 0)
  const valorVenta = conStock.reduce((s, p) => s + p.stock * p.precio_1, 0)
  const agotados = productos.filter(p => p.stock <= 0)
  const bajos = productos.filter(p => p.stock > 0 && p.stock <= 3)
  const bajoCosto = productos.filter(p => p.precio_1 > 0 && p.precio_1 < p.costo_promedio)
  const sinPrecio = productos.filter(p => p.precio_1 <= 0)
  const masValor = [...conStock].sort((a, b) => valor(b) - valor(a)).slice(0, 10)

  return (
    <>
      <h2>Dashboard</h2>
      <div className="kpis">
        <Kpi titulo="Productos" valor={productos.length.toLocaleString('es')} />
        <Kpi titulo="Valor del inventario (costo)" valor={dinero(valorCosto)} />
        <Kpi titulo="Valor del inventario (precio de venta)" valor={dinero(valorVenta)} tono="verde" />
        <Kpi titulo="Agotados" valor={agotados.length} tono="rojo" />
        <Kpi titulo="Stock bajo (1 a 3)" valor={bajos.length} tono="ambar" />
        <Kpi titulo="Precio menor al costo" valor={bajoCosto.length} tono="rojo" />
      </div>

      <MasVendidos filas={vendidos} />
      <Tabla titulo="Top 10: más dinero en inventario" filas={masValor}
        extra={['Valor', p => dinero(valor(p))]} />
      <Tabla titulo={`Precio menor al costo (${bajoCosto.length})`} filas={bajoCosto}
        extra={['Costo', p => dinero(p.costo_promedio)]} />
      <Tabla titulo={`Sin precio (${sinPrecio.length})`} filas={sinPrecio} />
      <Tabla titulo={`Stock bajo (${bajos.length})`} filas={bajos} />
    </>
  )
}

function MasVendidos({ filas }) {
  return (
    <details className="tabla" open>
      <summary>Top 20: más vendidos</summary>
      {filas.length === 0
        ? <p className="aviso">Todavía no hay ventas. Se cuentan solas cada vez que se carga el Excel y baja el stock.</p>
        : <div className="scroll"><table>
          <thead><tr><th>Código</th><th>Nombre</th><th>Vendidos</th><th>Últimos 30 días</th><th>Total vendido</th><th>Última venta</th></tr></thead>
          <tbody>
            {filas.map(v => (
              <tr key={v.codigo}>
                <td>{v.codigo}</td><td>{v.nombre}</td><td><b>{v.vendidos}</b></td><td>{v.vendidos_30_dias}</td>
                <td>{dinero(Number(v.total_vendido))}</td><td>{new Date(v.ultima_venta).toLocaleDateString('es')}</td>
              </tr>
            ))}
          </tbody>
        </table></div>}
    </details>
  )
}

export function Kpi({ titulo, valor, tono = '' }) {
  return <div className={`kpi ${tono}`}><span>{titulo}</span><b>{valor}</b></div>
}

function Tabla({ titulo, filas, extra }) {
  if (filas.length === 0) return null
  return (
    <details className="tabla" open={filas.length <= 10}>
      <summary>{titulo}</summary>
      <div className="scroll"><table>
        <thead><tr><th>Código</th><th>Nombre</th><th>Stock</th><th>Precio</th>{extra && <th>{extra[0]}</th>}</tr></thead>
        <tbody>
          {filas.map(p => (
            <tr key={p.codigo}>
              <td>{p.codigo}</td><td>{p.nombre}</td><td><Stock n={p.stock} /></td>
              <td>{dinero(p.precio_1)}</td>{extra && <td>{extra[1](p)}</td>}
            </tr>
          ))}
        </tbody>
      </table></div>
    </details>
  )
}
