-- Registro de ventas para estadísticas (los más vendidos).
-- Por ahora se deducen del stock: si al cargar el Excel un repuesto baja de 8 a 5, se anotan 3 vendidos.
-- Es aproximado: si en el mismo período entró mercadería, esa venta no se ve.
-- Cuando se conecte la facturación, se insertan las ventas reales con origen = 'factura'.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create table if not exists public.ventas (
  id bigint generated always as identity primary key,
  fecha timestamptz not null default now(),
  codigo text not null,
  cantidad int not null,
  precio numeric(10, 2) not null default 0, -- precio 1 de ese momento
  origen text not null default 'stock'
);
create index if not exists ventas_codigo on public.ventas (codigo);

alter table public.ventas enable row level security;
drop policy if exists "leer con sesion" on public.ventas;
create policy "leer con sesion" on public.ventas for select to authenticated using (true);
revoke insert, update, delete on public.ventas from anon, authenticated;
-- Este proyecto no da permisos solo a las tablas nuevas.
grant select on public.ventas to authenticated, service_role;
grant insert on public.ventas to service_role;

create or replace function public.registrar_venta()
returns trigger
language plpgsql
as $$
begin
  insert into public.ventas (codigo, cantidad, precio)
  values (new.codigo, old.stock - new.stock, new.precio_1);
  return null;
end
$$;

-- Solo cuando el stock baja; la carga del Excel actualiza el stock con upsert.
drop trigger if exists venta_por_stock on public.productos;
create trigger venta_por_stock after update of stock on public.productos
  for each row when (new.stock < old.stock) execute function public.registrar_venta();

-- Ranking listo para el Dashboard (security_invoker: respeta las reglas de arriba).
create or replace view public.mas_vendidos with (security_invoker = true) as
select v.codigo,
       p.nombre,
       sum(v.cantidad) as vendidos,
       coalesce(sum(v.cantidad) filter (where v.fecha > now() - interval '30 days'), 0) as vendidos_30_dias,
       sum(v.cantidad * v.precio) as total_vendido,
       max(v.fecha) as ultima_venta
from public.ventas v
left join public.productos p using (codigo)
group by v.codigo, p.nombre;

grant select on public.mas_vendidos to authenticated, service_role;
