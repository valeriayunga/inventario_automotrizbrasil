-- Stock mínimo de cada repuesto: cuántos quiere tener siempre el dueño (vacío = no avisa).
-- El Dashboard avisa "Bajo el mínimo" y lo pone en "Qué hay que pedir". Se edita en la ficha de la web.
-- También da permiso a la web para guardar la ubicación (página Ubicación), que faltaba.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
-- Después correr catalogo_orden.sql otra vez, para que el catálogo traiga el mínimo.
alter table public.productos add column if not exists stock_minimo int check (stock_minimo > 0);
grant update (ubicacion, stock_minimo) on public.productos to authenticated;
