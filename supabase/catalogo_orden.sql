-- Catálogo con los más vendidos primero: productos + cuántas unidades se vendieron (de supabase/ventas.sql).
-- La web la usa cuando no hay nada escrito en el buscador.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
-- Si algún día se agrega una columna nueva a productos, hay que volver a correrlo (p.* se fija al crearla).

drop view if exists public.productos_por_venta;
create view public.productos_por_venta with (security_invoker = true) as
select p.*, coalesce(v.vendidos, 0) as vendidos
from public.productos p
left join (select codigo, sum(cantidad) as vendidos from public.ventas group by codigo) v using (codigo);

grant select on public.productos_por_venta to authenticated, service_role;
