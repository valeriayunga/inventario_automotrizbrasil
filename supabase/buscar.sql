-- Búsqueda que tolera errores de escritura: rulimam, cruzeta, valbula, escania...
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces.

create extension if not exists pg_trgm with schema extensions;
create extension if not exists unaccent with schema extensions;
create extension if not exists fuzzystrmatch with schema extensions;

-- Cada palabra escrita debe estar en el nombre, igual o parecida (word_similarity >= 0.4).
-- Menos las de relleno (de, del, para...), que se saltan.
-- Números y palabras de menos de 4 letras van exactos: 1721 no debe traer 1712.
-- Sin índice: con ~2.000 productos recorrer la tabla es instantáneo.
-- Es security invoker (por defecto): respeta las reglas de politicas.sql.
create or replace function public.buscar_productos(q text)
returns setof public.productos
language sql stable
set search_path = public, extensions
as $$
  select p.*
  from public.productos p
  where p.codigo ilike '%' || trim(q) || '%'
     or p.cbarras ilike '%' || trim(q) || '%' -- código de barras (cbarras.sql)
     or not exists (
       select 1 from regexp_split_to_table(unaccent(trim(q)), '\s+') t
       where t <> ''
         -- Palabras de relleno que nadie pone en el nombre: "camisa del motor" = "camisa motor".
         and lower(t) not in ('de', 'del', 'la', 'el', 'los', 'las', 'lo', 'para', 'con', 'y', 'e', 'o', 'en', 'a', 'al', 'por', 'un', 'una')
         and p.nombre not ilike '%' || t || '%'
         and (t ~ '[0-9]' or length(t) < 4 or word_similarity(t, p.nombre) < 0.4)
     )
  order by
    -- 1. Código del repuesto exacto, aunque falten los ceros de adelante (2442 = 02442), y después
    --    código de barras exacto. El código va primero: algunos códigos de barras cortos son iguales
    --    al código de otro repuesto (00500 es el código de barras de 01249).
    ltrim(p.codigo, '0') ilike ltrim(trim(q), '0') desc,
    p.cbarras ilike trim(q) desc,
    p.codigo ilike '%' || trim(q) || '%' desc,
    -- 2. Menos letras cambiadas primero: cruzeta está a 1 de CRUCETA y a 3 de CRUZ.
    (select sum(coalesce(
       (select min(levenshtein(lower(t), lower(w)))
        from regexp_split_to_table(p.nombre, '[^A-Za-z0-9]+') w where w <> ''), 99))
     from regexp_split_to_table(unaccent(trim(q)), '\s+') t where t <> ''),
    p.nombre
$$;
