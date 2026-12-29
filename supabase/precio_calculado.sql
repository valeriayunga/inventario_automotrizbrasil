-- Repuestos sin precio en el sistema (precio 0): al cargar el Excel, pruebas.py pone
-- precio_1 = ULTcosto + IVA 15% ÷ 0.85 (como lo calcula el papá) y marca precio_calculado.
-- Las apps lo usan en el carrito y lo muestran resaltado como "calculado".
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
alter table public.productos add column if not exists precio_calculado boolean not null default false;

-- El catálogo (catalogo_orden.sql) fija las columnas al crearse: se vuelve a crear para que traiga la nueva.
drop view if exists public.productos_por_venta;
create view public.productos_por_venta with (security_invoker = true) as
select p.*, coalesce(v.vendidos, 0) as vendidos
from public.productos p
left join (select codigo, sum(cantidad) as vendidos from public.ventas group by codigo) v using (codigo);
grant select on public.productos_por_venta to authenticated, service_role;
