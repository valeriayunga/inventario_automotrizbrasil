import { createClient } from '@supabase/supabase-js'

// Columnas de productos que usan el catálogo y la ficha.
export const COLUMNAS = 'codigo,nombre,descripcion,imagen_url,stock,precio_1,precio_3,etiquetas,fotos,cbarras,ubicacion,stock_minimo'

export const supabase = createClient(import.meta.env.VITE_SUPABASE_URL, import.meta.env.VITE_SUPABASE_KEY)

// Supabase devuelve máximo 1000 filas por consulta, así que se piden por bloques.
export async function todas(tabla, columnas, orden) {
  const filas = []
  for (let desde = 0; ; desde += 1000) {
    const { data, error } = await supabase.from(tabla).select(columnas).order(orden).range(desde, desde + 999)
    if (error) throw error
    filas.push(...data)
    if (data.length < 1000) return filas
  }
}
