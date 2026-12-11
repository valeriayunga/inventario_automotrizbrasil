-- Código de barras (columna cbarras del Excel): lo lee la máquina del almacén y el buscador lo encuentra.
-- Algunos son códigos de barras de verdad (7894294012350) y otros el número del proveedor (47480-1590).
-- Se pega completo en Supabase > SQL Editor > Run. Después correr buscar.sql otra vez.
alter table public.productos add column if not exists cbarras text;
create index if not exists productos_cbarras on public.productos (cbarras);
