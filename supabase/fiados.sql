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

-- 4. DATOS DE PRUEBA (clientes inventados) para ver la interfaz.
-- Usa repuestos reales de tu tabla productos. Para borrarlos antes de usarla de verdad:
--   delete from public.fiados where cliente like '% (prueba)';
insert into public.fiados (cliente, codigo, cantidad, precio, fecha, pagado_el)
select c.cliente, p.codigo, c.cantidad, p.precio_1, now() - c.dias * interval '1 day', c.pagado
from (values
  (1, 'Taller Don Luis (prueba)',   2,  3, null::timestamptz),
  (2, 'Taller Don Luis (prueba)',   1, 10, null),
  (3, 'Taller Don Luis (prueba)',   4, 20, null),
  (4, 'Mecánica El Rayo (prueba)',  1,  5, null),
  (5, 'Mecánica El Rayo (prueba)',  2, 15, now() - interval '2 days'),
  (6, 'Carlos Pérez (prueba)',      1,  1, null),
  (7, 'Transportes Andina (prueba)',6, 25, null),
  (8, 'Transportes Andina (prueba)',2, 40, now() - interval '30 days')
) as c(n, cliente, cantidad, dias, pagado)
join (select codigo, precio_1, row_number() over (order by codigo) as n
      from public.productos where precio_1 > 0 limit 8) as p using (n)
where not exists (select 1 from public.fiados where cliente like '% (prueba)');
