-- Abonos: los clientes pagan montos (no repuesto por repuesto). Lo que debe = fiados - abonos.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create table if not exists public.abonos (
  id bigint generated always as identity primary key,
  fecha timestamptz not null default now(),
  cliente text not null check (trim(cliente) <> ''),
  monto numeric(10, 2) not null check (monto > 0)
);
create index if not exists abonos_cliente on public.abonos (cliente);

-- Con sesión se puede ver y anotar. Sin sesión, nada.
alter table public.abonos enable row level security;
drop policy if exists "leer con sesion" on public.abonos;
drop policy if exists "anotar con sesion" on public.abonos;
create policy "leer con sesion" on public.abonos for select to authenticated using (true);
create policy "anotar con sesion" on public.abonos for insert to authenticated with check (true);
revoke all on public.abonos from anon, authenticated;
grant select, insert on public.abonos to authenticated;
grant all on public.abonos to service_role;

-- Cuánto debe cada cliente: todo lo fiado menos todo lo abonado. Los que ya no deben no salen.
-- Mismas columnas que antes (cliente, repuestos, debe, desde) más fiado y abonado al final.
-- shortcut: "desde" es el primer fiado de siempre, aunque ya haya pagado deudas viejas; cerrar cuentas si molesta.
create or replace view public.deudas with (security_invoker = true) as
select cliente,
       count(*) filter (where fiado > 0) as repuestos,
       sum(fiado) - sum(abonado) as debe,
       min(fecha) filter (where fiado > 0) as desde,
       sum(fiado) as fiado,
       sum(abonado) as abonado
from (
  select cliente, cantidad * precio as fiado, 0::numeric as abonado, fecha from public.fiados where pagado_el is null
  union all
  select cliente, 0, monto, fecha from public.abonos
) m
group by cliente
having sum(fiado) - sum(abonado) > 0;

grant select on public.deudas to authenticated, service_role;
