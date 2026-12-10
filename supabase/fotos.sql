-- Varias fotos por repuesto (hasta 5): imagen_url sigue siendo la portada (la del catálogo)
-- y "fotos" guarda las demás (hasta 4). Se pega completo en Supabase > SQL Editor > Run.
-- Se puede correr varias veces.

alter table public.productos add column if not exists fotos text[] not null default '{}';

alter table public.productos drop constraint if exists fotos_maximo;
alter table public.productos add constraint fotos_maximo check (cardinality(fotos) <= 4);

-- Con sesión se puede editar también la lista de fotos (igual que la descripción y la portada).
grant update (fotos) on public.productos to authenticated;
