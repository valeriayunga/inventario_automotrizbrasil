-- Fiados: repuestos que se dan a mecánicos o clientes de confianza y se cobran a fin de mes.
-- Es solo un cuaderno de deudas: no toca el stock (el stock y las ventas salen del Excel).
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

-- 1. La tabla: cada fila es un repuesto fiado a alguien.
create table if not exists public.fiados (
  id bigint generated always as identity primary key,
  fecha timestamptz not null default now(),
  cliente text not null check (trim(cliente) <> ''),
  codigo text not null,
  cantidad int not null check (cantidad > 0),
  precio numeric(10, 2) not null check (precio >= 0), -- precio por unidad al momento de fiar
  pagado_el timestamptz -- vacío = todavía lo debe
);
create index if not exists fiados_cliente on public.fiados (cliente);

-- 2. Seguridad: con sesión se puede ver, anotar y marcar como pagado. Sin sesión, nada.
alter table public.fiados enable row level security;
drop policy if exists "leer con sesion" on public.fiados;
drop policy if exists "anotar con sesion" on public.fiados;
drop policy if exists "pagar con sesion" on public.fiados;
create policy "leer con sesion" on public.fiados for select to authenticated using (true);
create policy "anotar con sesion" on public.fiados for insert to authenticated with check (true);
create policy "pagar con sesion" on public.fiados for update to authenticated using (true) with check (true);

revoke all on public.fiados from anon, authenticated;
-- Este proyecto no da permisos solo a las tablas nuevas.
grant select, insert on public.fiados to authenticated;
grant update (pagado_el) on public.fiados to authenticated; -- solo se puede cambiar si está pagado
grant all on public.fiados to service_role;

-- 3. Cuánto debe cada cliente (lo que todavía no pagó).
create or replace view public.deudas with (security_invoker = true) as
select cliente,
       count(*) as repuestos,
       sum(cantidad * precio) as debe,
       min(fecha) as desde
from public.fiados
where pagado_el is null
group by cliente;

grant select on public.deudas to authenticated, service_role;
