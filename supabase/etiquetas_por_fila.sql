-- Etiquetas más rápidas al cargar el Excel (2026-12-29).
-- Antes, cada lote de 500 del Excel recalculaba las etiquetas de TODOS los productos
-- (~134 pasadas por toda la tabla): la carga fallaba con "statement timeout" y la base
-- quedaba lenta (también la app). Ahora cada producto calcula solo las suyas, en el
-- mismo momento en que se guarda, sin escribir dos veces.
-- Se pega en Supabase > SQL Editor > Run. Se puede correr varias veces.

create or replace function public.etiquetas_de_fila()
returns trigger
language plpgsql
as $$
begin
  new.etiquetas := coalesce(
    (select array_agg(f.grupo || ':' || f.nombre order by f.grupo, f.orden)
     from public.filtros f where new.nombre ~* f.patron),
    '{}');
  return new;
end
$$;

drop trigger if exists etiquetas_por_productos on public.productos;
create trigger etiquetas_por_productos before insert or update of nombre
  on public.productos for each row execute function public.etiquetas_de_fila();
