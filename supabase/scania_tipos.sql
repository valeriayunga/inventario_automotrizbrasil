-- Tipos de Scania por separado, como los de Mercedes: "SCANIA K360/380/410" lleva las tres etiquetas.
-- Solo si el nombre dice SCANIA; el número va con K o suelto (G380, P420 y P460 solo con su letra).
-- "Scania" pasa a "Scania (todos)", igual que Mercedes y VW. Se pega en Supabase > SQL Editor > Run.
delete from public.filtros where grupo = 'carro' and nombre = 'Scania';
insert into public.filtros (grupo, nombre, patron, orden) values
  ('carro', 'Scania K94', '^(?=.*SCANIA).*K94([^0-9]|$)', 7), -- solo con K: 94 suelto es medida (38*94*31.50)
  ('carro', 'Scania K124', '^(?=.*SCANIA).*(^|[^A-Z0-9.]|K|SCANIA)124([^0-9.]|$)', 7),
  ('carro', 'Scania K310', '^(?=.*SCANIA).*(^|[^A-Z0-9.]|K|SCANIA)310([^0-9.]|$)', 7),
  ('carro', 'Scania K340', '^(?=.*SCANIA).*(^|[^A-Z0-9.]|K|SCANIA)340([^0-9.]|$)', 7),
  ('carro', 'Scania K360', '^(?=.*SCANIA).*(^|[^A-Z0-9.]|K|SCANIA)360([^0-9.]|$)', 7),
  ('carro', 'Scania K380', '^(?=.*SCANIA).*((^|[^A-Z0-9.]|K|SCANIA)380([^0-9.]|$)|K38([^0-9]|$))', 7), -- K38: mal escrito en SITAC (01165)
  ('carro', 'Scania K410', '^(?=.*SCANIA).*(^|[^A-Z0-9.]|K|SCANIA)410([^0-9.]|$)', 7),
  ('carro', 'Scania G380', '^(?=.*SCANIA).*G380([^0-9]|$)', 7),
  ('carro', 'Scania P420', '^(?=.*SCANIA).*P420([^0-9]|$)', 7),
  ('carro', 'Scania P460', '^(?=.*SCANIA).*P460([^0-9]|$)', 7),
  ('carro', 'Scania (todos)', '(^|[^A-Z])(SCANIA)([^A-Z]|$)', 7)
on conflict (grupo, nombre) do update set patron = excluded.patron, orden = excluded.orden;
