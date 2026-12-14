-- Repuestos de motor Mercedes 352/366 (como Mercedes 1721). Sin punto al lado de los números,
-- para no confundir números de parte como 2.352. Al cambiar filtros, las etiquetas se recalculan solas.
insert into public.filtros (grupo, nombre, patron, orden)
values ('carro', 'Mercedes 352/366', '(^|[^0-9.])(352|366)([^0-9.]|$)', 3)
on conflict (grupo, nombre) do update set patron = excluded.patron, orden = excluded.orden;
