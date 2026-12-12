-- Cotizaciones: lo que se le cotizó a cada cliente, para saber después a cuánto le salió.
-- Es solo un registro: no toca el stock ni las ventas.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create table if not exists public.cotizaciones (
  id bigint generated always as identity primary key,
  fecha timestamptz not null default now(),
  cliente text not null check (trim(cliente) <> ''),
  -- Repuestos con el precio del momento: [{codigo, nombre, cant, precio}]
  items jsonb not null check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) > 0),
  total numeric(10, 2) not null check (total >= 0)
);
create index if not exists cotizaciones_cliente on public.cotizaciones (cliente);

-- Con sesión se puede ver, guardar y borrar (por si se guardó una por error). Sin sesión, nada.
alter table public.cotizaciones enable row level security;
drop policy if exists "leer con sesion" on public.cotizaciones;
drop policy if exists "guardar con sesion" on public.cotizaciones;
drop policy if exists "borrar con sesion" on public.cotizaciones;
drop policy if exists "editar con sesion" on public.cotizaciones;
create policy "leer con sesion" on public.cotizaciones for select to authenticated using (true);
create policy "guardar con sesion" on public.cotizaciones for insert to authenticated with check (true);
create policy "borrar con sesion" on public.cotizaciones for delete to authenticated using (true);
-- Editar: quitar o agregar repuestos (la web recalcula el total). Cliente y fecha no se cambian.
create policy "editar con sesion" on public.cotizaciones for update to authenticated using (true) with check (true);

revoke all on public.cotizaciones from anon, authenticated;
grant select, insert, delete on public.cotizaciones to authenticated;
grant update (items, total) on public.cotizaciones to authenticated;
grant all on public.cotizaciones to service_role;
