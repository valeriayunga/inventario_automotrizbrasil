-- PDF de las facturas (igual al RIDE del SRI), en un lugar PRIVADO de Supabase Storage.
-- Los sube backend/facturas_sri.py; en el Dashboard se abren tocando el número de factura.
-- Solo los ve quien entra con sesión (llevan nombre y cédula del cliente).
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.
insert into storage.buckets (id, name, public) values ('facturas', 'facturas', false)
on conflict (id) do update set public = false;

drop policy if exists "facturas con sesion" on storage.objects;
create policy "facturas con sesion" on storage.objects for select to authenticated using (bucket_id = 'facturas');
