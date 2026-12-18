import { createClient } from '@supabase/supabase-js'

// Columnas de productos que usan el catálogo y la ficha.
export const COLUMNAS = 'codigo,nombre,descripcion,imagen_url,stock,precio_1,precio_3,etiquetas,fotos,cbarras,ubicacion'

export const supabase = createClient(import.meta.env.VITE_SUPABASE_URL, import.meta.env.VITE_SUPABASE_KEY)
