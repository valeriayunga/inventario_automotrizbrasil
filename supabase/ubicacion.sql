-- Dónde está cada repuesto en el local (página Ubicación de la web, web/src/ubicaciones.js).
-- Se guarda como "M3-4-A" (estante 3, nivel 4, atrás; F = frente), "M3-4" (sin lado) o "CO" (lugares sin niveles, como la pared de colgantes).
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
-- Después correr catalogo_orden.sql otra vez, para que el catálogo (sin buscar) también traiga la ubicación.
alter table public.productos add column if not exists ubicacion text;
create index if not exists productos_ubicacion on public.productos (ubicacion);
-- La web (con sesión) puede guardar la ubicación; los demás campos siguen protegidos (politicas.sql).
grant update (ubicacion) on public.productos to authenticated;
