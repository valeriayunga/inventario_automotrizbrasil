-- "EURO" en el nombre también es la marca Euroricambi (EUROPARTS no).
-- Al cambiar la tabla filtros, las etiquetas de todos los productos se recalculan solas.
update public.filtros
set patron = '(^|[^A-Z])(EURORICAMBI|EURORIC|EURO)([^A-Z]|$)'
where grupo = 'marca' and nombre = 'Euroricambi';
