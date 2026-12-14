-- Motores Mercedes 352 y 366 por separado: "352/366" lleva las dos etiquetas.
-- Sin punto al lado de los números, para no confundir números de parte como 2.352.
delete from public.filtros where grupo = 'carro' and nombre = 'Mercedes 352/366';
insert into public.filtros (grupo, nombre, patron, orden) values
  ('carro', 'Mercedes 352', '(^|[^0-9.])(352)([^0-9.]|$)', 3),
  ('carro', 'Mercedes 366', '(^|[^0-9.])(366)([^0-9.]|$)', 3)
on conflict (grupo, nombre) do update set patron = excluded.patron, orden = excluded.orden;
