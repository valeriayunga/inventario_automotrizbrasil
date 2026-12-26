-- Facturas del SRI: ventas reales por repuesto y efectivo por depositar.
-- Las carga backend/facturas_sri.py (con la clave de acceso le pide el XML al SRI).
-- Sin datos del cliente: solo número, fecha, total y cuánto se pagó en efectivo.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

-- Cada repuesto vendido en una factura va a "ventas" con origen = 'factura'.
alter table public.ventas add column if not exists factura text;
create unique index if not exists ventas_factura_codigo on public.ventas (factura, codigo);
grant update on public.ventas to service_role;

create table if not exists public.facturas (
  clave text primary key,          -- clave de acceso de 49 dígitos
  numero text not null,            -- 001-001-000002829
  fecha date not null,
  total numeric(10, 2) not null,
  efectivo numeric(10, 2) not null default 0  -- forma de pago 01 (sin sistema financiero)
);
create index if not exists facturas_fecha on public.facturas (fecha);
alter table public.facturas enable row level security;
drop policy if exists "leer con sesion" on public.facturas;
create policy "leer con sesion" on public.facturas for select to authenticated using (true);
grant select on public.facturas to authenticated;
grant select, insert, update on public.facturas to service_role;

-- "Ya deposité": el efectivo hasta esa fecha ya está en el banco.
create table if not exists public.depositos (
  id bigint generated always as identity primary key,
  hasta date not null,
  efectivo numeric(10, 2) not null,
  creado timestamptz not null default now()
);
alter table public.depositos enable row level security;
drop policy if exists "con sesion" on public.depositos;
create policy "con sesion" on public.depositos for all to authenticated using (true) with check (true);
grant select, insert on public.depositos to authenticated;
grant select, insert on public.depositos to service_role;
