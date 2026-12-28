-- Facturas de los proveedores (SRI: comprobantes recibidos): a quién se compró y qué falta pagar.
-- Las carga backend/compras_sri.py. Los PDF van al mismo lugar privado "facturas".
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
-- "proveedores" (sin _sri) es otra tabla: la lista del programa de facturación (contactos.sql).

-- limpia un intento anterior que apuntaba a la tabla equivocada
drop policy if exists "cambiar con sesion" on public.proveedores;

create table if not exists public.proveedores_sri (
  ruc text primary key,
  nombre text not null,
  repuestos boolean not null default false  -- false: oficina, supermercado, banco... (no cuentan)
);
alter table public.proveedores_sri enable row level security;
drop policy if exists "leer con sesion" on public.proveedores_sri;
create policy "leer con sesion" on public.proveedores_sri for select to authenticated using (true);
drop policy if exists "cambiar con sesion" on public.proveedores_sri;
create policy "cambiar con sesion" on public.proveedores_sri for update to authenticated using (true) with check (true);
grant select on public.proveedores_sri to authenticated;
grant update (repuestos) on public.proveedores_sri to authenticated;
grant select, insert, update on public.proveedores_sri to service_role;

create table if not exists public.compras (
  clave text primary key,          -- clave de acceso de 49 dígitos
  ruc text not null,              -- proveedores_sri.ruc
  numero text not null,            -- 001-002-000000045
  fecha date not null,
  total numeric(10, 2) not null,
  vence date,                      -- fecha + plazo del crédito; vacío = de contado
  pagada date                      -- "Ya pagué"
);
create index if not exists compras_fecha on public.compras (fecha);
alter table public.compras enable row level security;
drop policy if exists "leer con sesion" on public.compras;
create policy "leer con sesion" on public.compras for select to authenticated using (true);
drop policy if exists "pagar con sesion" on public.compras;
create policy "pagar con sesion" on public.compras for update to authenticated using (true) with check (true);
grant select on public.compras to authenticated;
grant update (pagada) on public.compras to authenticated;
grant select, insert, update on public.compras to service_role;

-- Cada línea de la factura del proveedor: su código, su nombre y el costo unitario sin IVA.
create table if not exists public.compras_detalle (
  clave text not null,             -- compras.clave
  linea int not null,
  codigo_proveedor text not null,
  descripcion text not null,
  cantidad numeric(12, 4) not null,
  costo numeric(12, 4) not null,
  primary key (clave, linea)
);
-- Qué repuesto nuestro es cada código de cada proveedor (se revisa uno por uno).
create table if not exists public.equivalencias (
  ruc text not null,
  codigo_proveedor text not null,
  codigo text not null,            -- productos.codigo
  primary key (ruc, codigo_proveedor)
);
alter table public.compras_detalle enable row level security;
alter table public.equivalencias enable row level security;
drop policy if exists "leer con sesion" on public.compras_detalle;
create policy "leer con sesion" on public.compras_detalle for select to authenticated using (true);
drop policy if exists "leer con sesion" on public.equivalencias;
create policy "leer con sesion" on public.equivalencias for select to authenticated using (true);
grant select on public.compras_detalle, public.equivalencias to authenticated;
grant select, insert, update on public.compras_detalle, public.equivalencias to service_role;

-- Notas de crédito: devoluciones. El proveedor resta "total" de la factura "factura" (su número).
create table if not exists public.notas_credito (
  clave text primary key,
  ruc text not null,               -- proveedores_sri.ruc
  numero text not null,
  fecha date not null,
  total numeric(10, 2) not null,
  factura text not null,           -- número de la factura que se devuelve: 001-002-000060102
  motivo text
);
alter table public.notas_credito enable row level security;
drop policy if exists "leer con sesion" on public.notas_credito;
create policy "leer con sesion" on public.notas_credito for select to authenticated using (true);
grant select on public.notas_credito to authenticated;
grant select, insert, update on public.notas_credito to service_role;
