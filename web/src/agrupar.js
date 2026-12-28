// Como Object.groupBy, que no existe en navegadores algo viejos (Chrome antes de 2023): ahí la página quedaba en blanco.
export function agrupar(lista, clave) {
  const g = {}
  for (const x of lista) (g[clave(x)] ??= []).push(x)
  return g
}
