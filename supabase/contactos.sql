-- Clientes y proveedores (vienen de clientes.xls y provehedores.xls con backend/contactos.py).
-- Solo los datos importantes: código, nombre, RUC/cédula, correo, teléfono, dirección y ciudad.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create table if not exists public.clientes (
  codigo text primary key,
  nombre text not null,
  ruc text,
  email text,
  telefono text,
  direccion text,
  ciudad text
);
alter table public.clientes add column if not exists telefono text;
-- Apodo: lo ponen en la web ("El Gato", "Don Lucho"). El Excel no lo trae ni lo borra.
alter table public.clientes add column if not exists apodo text;
create table if not exists public.proveedores (like public.clientes including all);

-- Son datos personales (cédulas, correos): con sesión solo se pueden ver; sin sesión, nada.
-- Se cargan y actualizan solo desde el Excel con la clave de servicio.
alter table public.clientes enable row level security;
alter table public.proveedores enable row level security;
drop policy if exists "leer con sesion" on public.clientes;
drop policy if exists "leer con sesion" on public.proveedores;
drop policy if exists "apodo con sesion" on public.clientes;
create policy "leer con sesion" on public.clientes for select to authenticated using (true);
create policy "leer con sesion" on public.proveedores for select to authenticated using (true);
create policy "apodo con sesion" on public.clientes for update to authenticated using (true) with check (true);

revoke all on public.clientes, public.proveedores from anon, authenticated;
grant select on public.clientes, public.proveedores to authenticated;
grant update (apodo) on public.clientes to authenticated; -- con sesión solo se puede cambiar el apodo
grant all on public.clientes, public.proveedores to service_role;
