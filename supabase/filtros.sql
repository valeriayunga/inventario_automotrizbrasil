-- Filtros y etiquetas que comparten la web y el celular: se sacan del nombre del artículo
-- porque el Excel trae vacías marca y categoría. Cada patrón es una expresión regular.
-- Para agregar un carro o una marca: Supabase > Table Editor > filtros > Insert row
-- (grupo: carro, sistema, tipo, marca u original). No hace falta tocar las apps.
-- Se pega completo en Supabase > SQL Editor > Run. Se puede correr varias veces,
-- pero vuelve a dejar la lista como está aquí (borra lo agregado a mano).

create table if not exists public.filtros (
  grupo text not null,
  nombre text not null,
  patron text not null,
  orden int not null default 0,
  primary key (grupo, nombre)
);

alter table public.filtros enable row level security;
drop policy if exists "leer con sesion" on public.filtros;
create policy "leer con sesion" on public.filtros for select to authenticated using (true);
revoke insert, update, delete on public.filtros from anon, authenticated;
-- Este proyecto no da permisos solo a las tablas nuevas: sin esto, "permission denied".
grant select on public.filtros to authenticated, service_role;

-- Etiquetas guardadas en cada producto ('carro:Mercedes 1721', 'marca:Mahle', ...). Las apps
-- las leen como una columna más y filtran con etiquetas=cs.{...}. Se guardan en vez de
-- calcularse en cada búsqueda porque revisar 134 patrones por producto tardaba más de 8 s.
drop function if exists public.etiquetas(public.productos);
alter table public.productos add column if not exists etiquetas text[] not null default '{}';
create index if not exists productos_etiquetas on public.productos using gin (etiquetas);

-- Recalcula todas: un patrón a la vez sobre toda la tabla (rápido, ~1 s).
create or replace function public.actualizar_etiquetas()
returns trigger
language plpgsql
as $$
declare f record;
begin
  update public.productos set etiquetas = '{}' where etiquetas <> '{}';
  for f in select * from public.filtros order by grupo, orden loop
    update public.productos set etiquetas = etiquetas || (f.grupo || ':' || f.nombre)
    where nombre ~* f.patron;
  end loop;
  return null;
end
$$;

-- Se recalculan solas al editar la tabla filtros o al cargar el Excel (cambia el nombre).
-- La actualización de arriba solo toca etiquetas, así que no vuelve a disparar el trigger.
drop trigger if exists etiquetas_por_filtros on public.filtros;
create trigger etiquetas_por_filtros after insert or update or delete or truncate
  on public.filtros for each statement execute function public.actualizar_etiquetas();

drop trigger if exists etiquetas_por_productos on public.productos;
create trigger etiquetas_por_productos after insert or update of nombre
  on public.productos for each statement execute function public.actualizar_etiquetas();

truncate public.filtros;
insert into public.filtros (grupo, nombre, patron, orden) values
  ('carro', 'Mercedes 1721', '(^|[^0-9])(1721)([^0-9]|$)', 0),
  ('carro', 'Mercedes 1620/1720/1722', '(^|[^0-9])(1620|1720|1722)([^0-9]|$)', 1),
  ('carro', 'Mercedes 1318', '(^|[^0-9])(1313|1318)([^0-9]|$)', 2),
  -- Motores 352 y 366, cada uno con su etiqueta (sin punto al lado, para no confundir números de parte como 2.352).
  ('carro', 'Mercedes 352', '(^|[^0-9.])(352)([^0-9.]|$)', 3),
  ('carro', 'Mercedes 366', '(^|[^0-9.])(366)([^0-9.]|$)', 3),
  ('carro', 'Mercedes (todos)', '(^|[^A-Z])(MB|MERCEDES|ACTROS|ATEGO|O500)([^A-Z]|$)|(^|[^0-9])(1113|1313|1318|1419|1525|1620|1636|1720|1721|1722|1723|1728|1730|1924|1938|2632|352|366)([^0-9]|$)', 3),
  ('carro', 'VW 17210', '(^|[^0-9])(17210|17-210|17/210)([^0-9]|$)', 4),
  ('carro', 'VW 9150', '(^|[^0-9])(9150|9-150|9/150)([^0-9]|$)', 5),
  ('carro', 'VW (todos)', '(^|[^A-Z])(VW|VOLKSWAGEN)([^A-Z]|$)|(^|[^0-9])(17210|17220|17230|17260|9150|9/150|13180|15180|24250)([^0-9]|$)', 6),
  -- Tipos de Scania: solo si dice SCANIA; con K o el número suelto (G380, P420 y P460 solo con su letra).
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
  ('carro', 'Scania (todos)', '(^|[^A-Z])(SCANIA)([^A-Z]|$)', 7),
  ('carro', 'Hino', '(^|[^A-Z])(HINO|DUTRO)([^A-Z]|$)', 8),
  ('carro', 'Isuzu', '(^|[^A-Z])(ISUZU|NPR|NKR|NHR)([^A-Z]|$)', 9),
  ('carro', 'Mitsubishi', '(^|[^A-Z])(MITSUBISHI|CANTER|FUSO)([^A-Z]|$)', 10),
  ('carro', 'Ford', '(^|[^A-Z])(FORD)([^A-Z]|$)', 11),
  ('carro', 'Volvo', '(^|[^A-Z])(VOLVO)([^A-Z]|$)', 12),
  ('carro', 'Toyota', '(^|[^A-Z])(TOYOTA)([^A-Z]|$)', 13),
  ('carro', 'Kenworth', '(^|[^A-Z])(KENWORTH)([^A-Z]|$)', 14),
  ('sistema', 'Motor', '(^|[^A-Z0-9])(MOTOR|PISTON|CAMISA|BIELA|CIGUE|CABEZOTE|BANCADA|LEVAS|TAPAVALV|CARTER|DESCARBON|TURBO|BALANCIN)', 0),
  ('sistema', 'Caja de cambios', '(^|[^A-Z0-9])(CAJA|SINCRONIZ|CAMBIOS|EATON|ZF|ORQUILLA|1RA|2DA|3RA|4TA|5TA|6TA)', 1),
  ('sistema', 'Embrague', '(^|[^A-Z0-9])(EMBRAGUE|COLLARIN|PLATO|BUSTER)', 2),
  ('sistema', 'Frenos y aire', '(^|[^A-Z0-9])(FRENO|ZAPATA|TAMBOR|PULMON|RACHE|COMPRESOR|SECADOR|KNORR|WABCO|BOMBONA|DIAFRAGMA|PARQUEO)', 3),
  ('sistema', 'Suspensión', '(^|[^A-Z0-9])(AMORTIGUADOR|HOJA|RESORTE|ESTABILIZAD|BOCIN|JAMAICA|GEMELO|COLGANTE|MUELLE|BALLESTA)', 4),
  ('sistema', 'Dirección', '(^|[^A-Z0-9])(DIRECCION|TERMINAL|ROTULA|BARRA)', 5),
  ('sistema', 'Cardán y diferencial', '(^|[^A-Z0-9])(CARDAN|CRUCETA|CORONA|DIFERENCIAL|SATELITE|PLANETARIO|CORREDIZO|YOYO)', 6),
  ('sistema', 'Ruedas y rulimanes', '(^|[^A-Z0-9])(RULIMAN|RUEDA|MAZA|CANASTILLA)', 7),
  ('sistema', 'Enfriamiento', '(^|[^A-Z0-9])(RADIADOR|AGUA|TERMOSTATO|VENTILADOR|VISCOSO|INTERCOOLER)', 8),
  ('sistema', 'Eléctrico', '(^|[^A-Z0-9])(ALTERNADOR|ARRANQUE|SWICH|RELAY|SENSOR|24V|12V|FLASH|INDUCIDO|BENDIX|CONMUTADOR|PARPADOR|LUCES|CHISPEADOR)', 9),
  ('sistema', 'Combustible', '(^|[^A-Z0-9])(INYECCION|COMBUSTIBLE|TOBERA|ACELERADOR)', 10),
  ('sistema', 'Escape y admisión', '(^|[^A-Z0-9])(ESCAPE|ADMISION|MULTIPLE)', 11),
  ('sistema', 'Filtros', '(^|[^A-Z0-9])(FILTRO|PREFILTRO|DEPURADOR)', 12),
  ('sistema', 'Bandas y poleas', '(^|[^A-Z0-9])(BANDA|POLEA|TEMPLADOR|TENSOR)', 13),
  ('sistema', 'Pernos y tuercas', '(^|[^A-Z0-9])(PERNO|TUERCA|RODELA|SEGURO|ABRAZADERA|ESPARRAGO|CHAVETA)', 14),
  ('tipo', 'Abrazadera', '^ABRAZADERA', 0),
  ('tipo', 'Amortiguador', '^AMORTIGUADOR', 1),
  ('tipo', 'Banda', '^BANDA', 2),
  ('tipo', 'Base', '^BASE', 3),
  ('tipo', 'Bocín', '^BOCIN', 4),
  ('tipo', 'Bomba', '^BOMBA', 5),
  ('tipo', 'Brazo', '^BRAZO', 6),
  ('tipo', 'Brida', '^BRIDA', 7),
  ('tipo', 'Buje', '^BUJE', 8),
  ('tipo', 'Cable', '^CABLE', 9),
  ('tipo', 'Camisa', '^CAMISA', 10),
  ('tipo', 'Canastilla', '^CANASTILLA', 11),
  ('tipo', 'Caucho', '^CAUCHO', 12),
  ('tipo', 'Cañería', '^CA.ERIA', 13),
  ('tipo', 'Chapa', '^CHAPA', 14),
  ('tipo', 'Cilindro', '^CILINDRO', 15),
  ('tipo', 'Cono', '^CONO', 16),
  ('tipo', 'Cruceta', '^CRUCETA', 17),
  ('tipo', 'Disco', '^DISCO', 18),
  ('tipo', 'Eje', '^EJE', 19),
  ('tipo', 'Empaque', '^EMPAQUE', 20),
  ('tipo', 'Filtro', '^FILTRO', 21),
  ('tipo', 'Hoja', '^HOJA', 22),
  ('tipo', 'Juego / Kit', '^(JGO|KIT)', 23),
  ('tipo', 'Manguera', '^MANGUERA', 24),
  ('tipo', 'Perno', '^PERNO', 25),
  ('tipo', 'Pin', '^PIN([^A-Z]|$)', 26),
  ('tipo', 'Pista', '^PISTA', 27),
  ('tipo', 'Piñón', '^PI.ON', 28),
  ('tipo', 'Polea', '^POLEA', 29),
  ('tipo', 'Rache', '^RACHE', 30),
  ('tipo', 'Resorte', '^RESORTE', 31),
  ('tipo', 'Retén', '^RETEN', 32),
  ('tipo', 'Rin', '^RIN', 33),
  ('tipo', 'Rodela', '^RODELA', 34),
  ('tipo', 'Rulimán', '^RULIMAN', 35),
  ('tipo', 'Seguro', '^SEGURO', 36),
  ('tipo', 'Sincronizado', '^SINCRONIZADO', 37),
  ('tipo', 'Swich', '^SWICH', 38),
  ('tipo', 'Tambor', '^TAMBOR', 39),
  ('tipo', 'Tapa', '^TAPA', 40),
  ('tipo', 'Terminal', '^TERMINAL', 41),
  ('tipo', 'Trompo', '^TROMPO', 42),
  ('tipo', 'Tuerca', '^TUERCA', 43),
  ('tipo', 'Válvula', '^VALVULA', 44),
  ('marca', 'Bosch', '(^|[^A-Z])(BOSCH)([^A-Z]|$)', 0),
  ('marca', 'Cofap', '(^|[^A-Z])(COFAP)([^A-Z]|$)', 1),
  ('marca', 'Controil', '(^|[^A-Z])(CONTROIL)([^A-Z]|$)', 2),
  ('marca', 'Cosibo', '(^|[^A-Z])(COSIBO)([^A-Z]|$)', 3),
  ('marca', 'Dayco', '(^|[^A-Z])(DAYCO)([^A-Z]|$)', 4),
  ('marca', 'Dellarosa', '(^|[^A-Z])(DELLAROSA)([^A-Z]|$)', 5),
  ('marca', 'Eaton', '(^|[^A-Z])(EATON)([^A-Z]|$)', 6),
  ('marca', 'Elefante', '(^|[^A-Z])(ELEFANTE)([^A-Z]|$)', 7),
  -- "EURO" solo también es Euroricambi (pero no EUROPARTS, que es otra marca).
  ('marca', 'Euroricambi', '(^|[^A-Z])(EURORICAMBI|EURORIC|EURO)([^A-Z]|$)', 8),
  ('marca', 'FAG', '(^|[^A-Z])(FAG)([^A-Z]|$)', 9),
  ('marca', 'Fania', '(^|[^A-Z])(FANIA)([^A-Z]|$)', 10),
  ('marca', 'Febi', '(^|[^A-Z])(FEBI)([^A-Z]|$)', 11),
  ('marca', 'Gates', '(^|[^A-Z])(GATES)([^A-Z]|$)', 12),
  ('marca', 'HCS', '(^|[^A-Z])(HCS)([^A-Z]|$)', 13),
  ('marca', 'Hoken', '(^|[^A-Z])(HOKEN)([^A-Z]|$)', 14),
  ('marca', 'INA', '(^|[^A-Z])(INA)([^A-Z]|$)', 15),
  ('marca', 'Incodiesel', '(^|[^A-Z])(INCODIESEL)([^A-Z]|$)', 16),
  ('marca', 'Irma', '(^|[^A-Z])(IRMA)([^A-Z]|$)', 17),
  ('marca', 'KS', '(^|[^A-Z])(KS)([^A-Z]|$)', 18),
  ('marca', 'Knorr', '(^|[^A-Z])(KNORR)([^A-Z]|$)', 19),
  ('marca', 'Kostal', '(^|[^A-Z])(KOSTAL)([^A-Z]|$)', 20),
  ('marca', 'Koyo', '(^|[^A-Z])(KOYO)([^A-Z]|$)', 21),
  ('marca', 'LuK', '(^|[^A-Z])(LUK)([^A-Z]|$)', 22),
  ('marca', 'Mahle', '(^|[^A-Z])(MAHLE)([^A-Z]|$)', 23),
  ('marca', 'Marilia', '(^|[^A-Z])(MARILIA)([^A-Z]|$)', 24),
  ('marca', 'Masiero', '(^|[^A-Z])(MASIERO)([^A-Z]|$)', 25),
  ('marca', 'Mecpar', '(^|[^A-Z])(MECPAR)([^A-Z]|$)', 26),
  ('marca', 'Meritor', '(^|[^A-Z])(MERITOR)([^A-Z]|$)', 27),
  ('marca', 'MWM', '(^|[^A-Z])(MWM)([^A-Z]|$)', 28),
  ('marca', 'Nakata', '(^|[^A-Z])(NAKATA)([^A-Z]|$)', 29),
  ('marca', 'NSK', '(^|[^A-Z])(NSK)([^A-Z]|$)', 30),
  ('marca', 'NTN', '(^|[^A-Z])(NTN)([^A-Z]|$)', 31),
  ('marca', 'Okami', '(^|[^A-Z])(OKAMI)([^A-Z]|$)', 32),
  ('marca', 'REI', '(^|[^A-Z])(REI)([^A-Z]|$)', 33),
  ('marca', 'Reserplastic', '(^|[^A-Z])(RESERPLASTIC)([^A-Z]|$)', 34),
  ('marca', 'Rigitec', '(^|[^A-Z])(RIGITEC)([^A-Z]|$)', 35),
  ('marca', 'Robiel', '(^|[^A-Z])(ROBIEL)([^A-Z]|$)', 36),
  ('marca', 'Sabo', '(^|[^A-Z])(SABO)([^A-Z]|$)', 37),
  ('marca', 'Sachs', '(^|[^A-Z])(SACHS)([^A-Z]|$)', 38),
  ('marca', 'Sampa', '(^|[^A-Z])(SAMPA)([^A-Z]|$)', 39),
  ('marca', 'Schadek', '(^|[^A-Z])(SCHADEK|SCHADEX)([^A-Z]|$)', 40), -- SCHADEX: mal escrito en SITAC
  ('marca', 'SKF', '(^|[^A-Z])(SKF)([^A-Z]|$)', 41),
  ('marca', 'Tecfil', '(^|[^A-Z])(TECFIL)([^A-Z]|$)', 42),
  ('marca', 'Timken', '(^|[^A-Z])(TIMKEN)([^A-Z]|$)', 43),
  ('marca', 'TMV', '(^|[^A-Z])(TMV)([^A-Z]|$)', 44),
  ('marca', 'Topdiesel', '(^|[^A-Z])(TOPDIESEL)([^A-Z]|$)', 45),
  ('marca', 'Trucktec', '(^|[^A-Z])(TRUCKTEC)([^A-Z]|$)', 46),
  ('marca', 'TRW', '(^|[^A-Z])(TRW)([^A-Z]|$)', 47),
  ('marca', 'Urba', '(^|[^A-Z])(URBA)([^A-Z]|$)', 48),
  ('marca', 'Vannucci', '(^|[^A-Z])(VANNUCCI)([^A-Z]|$)', 49),
  ('marca', 'Wabco', '(^|[^A-Z])(WABCO)([^A-Z]|$)', 50),
  ('marca', 'ZF', '(^|[^A-Z])(ZF)([^A-Z]|$)', 51),
  ('marca', 'B-Rho', '(^|[^A-Z])(B-RHO)([^A-Z]|$)', 52),
  ('marca', 'DT Spare Parts', '(^|[^A-Z])(DT)([^A-Z]|$)', 53),
  ('marca', 'Elring', '(^|[^A-Z])(ELRING|ERLING)([^A-Z]|$)', 54),
  ('marca', 'MIC', '(^|[^A-Z])MIC ?[0-9]', 55),
  ('marca', 'OE Germany', '(^|[^A-Z])(OE GERMANY)([^A-Z]|$)', 56),
  ('marca', 'Stahl', '(^|[^A-Z])(STAHL|STHAL)([^A-Z]|$)', 57),
  -- SM: en las bancadas MAHLE "SM48333" es el código de Mahle, no la marca SM.
  ('marca', 'SM', '^(?!.*MAHLE).*(^|[^A-Z])SM([^A-Z]|$)', 58),
  -- SORL a veces va pegado al número de parte: "SORLRD5-...".
  ('marca', 'SORL', '(^|[^A-Z])SORL', 59),
  ('marca', 'SAP', '(^|[^A-Z])SAP([^A-Z]|$)', 60), -- SAP1016L también
  ('marca', 'Recflex', '(^|[^A-Z])RECFLEX([^A-Z]|$)', 61),
  -- En SITAC Cabovel está escrito CAVOBEL.
  ('marca', 'LNG', '(^|[^A-Z])LNG([^A-Z]|$)', 62),
  ('marca', 'Bull', '(^|[^A-Z])BULL([^A-Z]|$)', 63),
  ('marca', 'Fey', '(^|[^A-Z])FEY([^A-Z]|$)', 64),
  ('marca', 'Jamaica', 'JAMAICA', 65),
  ('marca', 'OML', '(^|[^A-Z])OML([^A-Z]|$)', 66),
  ('marca', 'Peter', '(^|[^A-Z])PETERS?([^A-Z]|$)', 67),
  ('marca', 'BR Company', '(^|[^A-Z])BR ?COMPANY', 68),
  ('marca', 'VDC', '(^|[^A-Z])VDC([^A-Z]|$)', 69),
  ('marca', 'Corteco', 'CORTECO', 70),
  ('marca', 'Fersa', 'FERSA', 71),
  ('marca', 'HNTC', '(^|[^A-Z])HNTC([^A-Z]|$)', 72),
  ('marca', 'DNI', '(^|[^A-Z])DNI([^A-Z]|$)', 73),
  ('marca', 'Cabovel', 'CAVOBEL|CABOVEL', 74),
  ('marca', 'ZM', '(^|[^A-Z])ZM([^A-Z]|$)', 75), -- ZM531, ZM-810 también
  ('original', 'Original', '(^|[^A-Z])(ORIGINAL)([^A-Z]|$)', 0);
