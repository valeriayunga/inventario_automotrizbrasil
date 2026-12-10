-- Reglas de seguridad (RLS): solo usuarios con sesión pueden ver y editar.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
-- El backend usa la clave secreta, que se salta estas reglas.

-- 1. Borrar las reglas anteriores de la tabla productos y del bucket de fotos.
do $$
declare p record;
begin
  for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'productos' loop
    execute format('drop policy %I on public.productos', p.policyname);
  end loop;
  for p in select policyname from pg_policies where schemaname = 'storage' and tablename = 'objects'
           and (coalesce(qual, '') || coalesce(with_check, '')) like '%productos%' loop
    execute format('drop policy %I on storage.objects', p.policyname);
  end loop;
end $$;

-- 2. Productos: con sesión se puede leer, y editar solo la descripción y la foto.
alter table public.productos enable row level security;

create policy "leer con sesion" on public.productos
  for select to authenticated using (true);

create policy "editar con sesion" on public.productos
  for update to authenticated using (true) with check (true);

revoke insert, update, delete on public.productos from anon, authenticated;
grant update (descripcion, imagen_url) on public.productos to authenticated;
-- La columna fotos (fotos.sql) también se puede editar; correr fotos.sql después de este archivo.
grant update (fotos) on public.productos to authenticated;

-- 3. Fotos: con sesión se pueden subir y reemplazar. Verlas sigue siendo público (bucket público).
create policy "ver fotos con sesion" on storage.objects
  for select to authenticated using (bucket_id = 'productos');

create policy "subir fotos con sesion" on storage.objects
  for insert to authenticated with check (bucket_id = 'productos');

create policy "reemplazar fotos con sesion" on storage.objects
  for update to authenticated using (bucket_id = 'productos') with check (bucket_id = 'productos');
