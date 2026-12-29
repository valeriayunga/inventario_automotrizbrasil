-- Etiquetas de envío mandadas a imprimir desde el celular. El programa de la tienda
-- (impresora/etiquetas.py) las imprime en la Epson y las borra.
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

-- Etiquetas térmicas de producto (54 × 27 mm) también van por aquí: tipo 'pequena' (caja pequeña,
-- 1 etiqueta) o 'grande' (caja grande, 2 etiquetas); nombre = texto de la etiqueta.
alter table public.impresiones add column if not exists tipo text not null default 'envio'
  check (tipo in ('envio', 'pequena', 'grande'));
alter table public.impresiones add column if not exists codigo text;
-- Etiqueta de envío pequeña (10 cm de ancho, para paquetes chicos), igual que el botón Pequeña de la web.
alter table public.impresiones add column if not exists chica boolean not null default false;
alter table public.impresiones add column if not exists copias int not null default 1
  check (copias between 1 and 50);
-- Hoja de envío para devolver repuestos a un proveedor: muestra "RUC" entero en vez de "C.I." (desde el celular).
alter table public.impresiones add column if not exists proveedor boolean not null default false;
