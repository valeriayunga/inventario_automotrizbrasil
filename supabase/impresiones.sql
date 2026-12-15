-- Etiquetas de envío mandadas a imprimir desde el celular. La web (abierta en la compu de la
-- impresora) las ve, las imprime y las borra.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create table if not exists public.impresiones (
  id bigint generated always as identity primary key,
  creado timestamptz not null default now(),
  nombre text not null check (trim(nombre) <> ''),
  ruc text,
  destino text
);

-- Con sesión se puede ver, mandar y borrar (al imprimir). Sin sesión, nada.
alter table public.impresiones enable row level security;
drop policy if exists "con sesion" on public.impresiones;
create policy "con sesion" on public.impresiones for all to authenticated using (true) with check (true);
revoke all on public.impresiones from anon, authenticated;
grant select, insert, delete on public.impresiones to authenticated;
grant all on public.impresiones to service_role;
