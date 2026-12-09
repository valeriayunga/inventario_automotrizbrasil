// Filtros sacados del nombre del artículo: el Excel trae vacías marca y categoría.
// Cada filtro es una expresión regular que Supabase aplica al nombre (imatch).

// Palabras que empiezan así: VALVULA también encuentra VALVULAS.
String _p(List<String> w) => '(^|[^A-Z0-9])(${w.join('|')})';
// Palabra completa: MB no encuentra MBX, pero VW sí encuentra VW17210.
String _w(List<String> w) => '(^|[^A-Z])(${w.join('|')})([^A-Z]|\$)';
// Número exacto: 1721 (Mercedes) no encuentra 17210 (VW).
String _n(List<String> w) => '(^|[^0-9])(${w.join('|')})([^0-9]|\$)';

final carros = <String, String>{
  'Mercedes 1721': _n(['1721']),
  'Mercedes 1620/1720/1722': _n(['1620', '1720', '1722']),
  'Mercedes 1318': _n(['1313', '1318']),
  'Mercedes (todos)':
      '${_w(['MB', 'MERCEDES', 'ACTROS', 'ATEGO', 'O500'])}|${_n(['1113', '1313', '1318', '1419', '1525', '1620', '1636', '1720', '1721', '1722', '1723', '1728', '1730', '1924', '1938', '2632', '352', '366'])}',
  'VW 17210': _n(['17210', '17-210', '17/210']),
  'VW 9150': _n(['9150', '9-150', '9/150']),
  'VW (todos)':
      '${_w(['VW', 'VOLKSWAGEN'])}|${_n(['17210', '17220', '17230', '17260', '9150', '9/150', '13180', '15180', '24250'])}',
  'Scania': _w(['SCANIA']),
  'Hino': _w(['HINO', 'DUTRO']),
  'Isuzu': _w(['ISUZU', 'NPR', 'NKR', 'NHR']),
  'Mitsubishi': _w(['MITSUBISHI', 'CANTER', 'FUSO']),
  'Ford': _w(['FORD']),
  'Volvo': _w(['VOLVO']),
  'Toyota': _w(['TOYOTA']),
  'Kenworth': _w(['KENWORTH']),
};

final sistemas = <String, String>{
  'Motor': _p(['MOTOR', 'PISTON', 'CAMISA', 'BIELA', 'CIGUE', 'CABEZOTE', 'BANCADA', 'LEVAS', 'TAPAVALV', 'CARTER', 'DESCARBON', 'TURBO', 'BALANCIN']),
  'Caja de cambios': _p(['CAJA', 'SINCRONIZ', 'CAMBIOS', 'EATON', 'ZF', 'ORQUILLA', '1RA', '2DA', '3RA', '4TA', '5TA', '6TA']),
  'Embrague': _p(['EMBRAGUE', 'COLLARIN', 'PLATO', 'BUSTER']),
  'Frenos y aire': _p(['FRENO', 'ZAPATA', 'TAMBOR', 'PULMON', 'RACHE', 'COMPRESOR', 'SECADOR', 'KNORR', 'WABCO', 'BOMBONA', 'DIAFRAGMA', 'PARQUEO']),
  'Suspensión': _p(['AMORTIGUADOR', 'HOJA', 'RESORTE', 'ESTABILIZAD', 'BOCIN', 'JAMAICA', 'GEMELO', 'COLGANTE', 'MUELLE', 'BALLESTA']),
  'Dirección': _p(['DIRECCION', 'TERMINAL', 'ROTULA', 'BARRA']),
  'Cardán y diferencial': _p(['CARDAN', 'CRUCETA', 'CORONA', 'DIFERENCIAL', 'SATELITE', 'PLANETARIO', 'CORREDIZO', 'YOYO']),
  'Ruedas y rulimanes': _p(['RULIMAN', 'RUEDA', 'MAZA', 'CANASTILLA']),
  'Enfriamiento': _p(['RADIADOR', 'AGUA', 'TERMOSTATO', 'VENTILADOR', 'VISCOSO', 'INTERCOOLER']),
  'Eléctrico': _p(['ALTERNADOR', 'ARRANQUE', 'SWICH', 'RELAY', 'SENSOR', '24V', '12V', 'FLASH', 'INDUCIDO', 'BENDIX', 'CONMUTADOR', 'PARPADOR', 'LUCES', 'CHISPEADOR']),
  'Combustible': _p(['INYECCION', 'COMBUSTIBLE', 'TOBERA', 'ACELERADOR']),
  'Escape y admisión': _p(['ESCAPE', 'ADMISION', 'MULTIPLE']),
  'Filtros': _p(['FILTRO', 'PREFILTRO', 'DEPURADOR']),
  'Bandas y poleas': _p(['BANDA', 'POLEA', 'TEMPLADOR', 'TENSOR']),
  'Pernos y tuercas': _p(['PERNO', 'TUERCA', 'RODELA', 'SEGURO', 'ABRAZADERA', 'ESPARRAGO', 'CHAVETA']),
};

// Tipo de pieza = primera palabra del nombre. El punto cubre la Ñ (PIÑON, CAÑERIA).
final tipos = Map.fromEntries(_tipos.entries.toList()
  ..sort((a, b) => a.key.compareTo(b.key)));

final _tipos = <String, String>{
  for (final t in [
    'Abrazadera', 'Amortiguador', 'Banda', 'Base', 'Bocín', 'Bomba', 'Brazo', 'Brida',
    'Buje', 'Cable', 'Camisa', 'Canastilla', 'Caucho', 'Chapa', 'Cilindro', 'Cono',
    'Cruceta', 'Disco', 'Eje', 'Empaque', 'Filtro', 'Hoja', 'Manguera', 'Perno',
    'Pista', 'Polea', 'Rache', 'Resorte', 'Retén', 'Rin', 'Rodela', 'Rulimán',
    'Seguro', 'Sincronizado', 'Swich', 'Tambor', 'Tapa', 'Terminal', 'Trompo',
    'Tuerca', 'Válvula',
  ])
    t: '^${_sinTildes(t).toUpperCase()}',
  'Cañería': '^CA.ERIA',
  'Juego / Kit': '^(JGO|KIT)',
  'Pin': '^PIN([^A-Z]|\$)',
  'Piñón': '^PI.ON',
};

String _sinTildes(String s) => s
    .replaceAll('á', 'a')
    .replaceAll('é', 'e')
    .replaceAll('í', 'i')
    .replaceAll('ó', 'o')
    .replaceAll('ú', 'u');

// Marca del repuesto (el fabricante, no el carro), tal como aparece en el nombre.
final marcasRepuesto = <String, String>{
  for (final m in [
    'Bosch', 'Cofap', 'Controil', 'Cosibo', 'Dayco', 'Dellarosa', 'Eaton',
    'Elefante', 'Euroricambi', 'FAG', 'Fania', 'Febi', 'Gates', 'HCS', 'Hoken',
    'INA', 'Incodiesel', 'Irma', 'KS', 'Knorr', 'Kostal', 'Koyo', 'LuK', 'Mahle',
    'Marilia', 'Masiero', 'Mecpar', 'Meritor', 'MWM', 'Nakata', 'NSK', 'NTN',
    'Okami', 'REI', 'Reserplastic', 'Rigitec', 'Robiel', 'Sabo', 'Sachs', 'Sampa',
    'Schadek', 'SKF', 'Tecfil', 'Timken', 'TMV', 'Topdiesel', 'Trucktec', 'TRW',
    'Urba', 'Vannucci', 'Wabco', 'ZF',
  ])
    m: _w([m.toUpperCase()]),
  'B-Rho': _w(['B-RHO']),
  'DT Spare Parts': _w(['DT']),
  'Elring': _w(['ELRING', 'ERLING']),
  'MIC': '(^|[^A-Z])MIC ?[0-9]',
  'OE Germany': _w(['OE GERMANY']),
  'Stahl': _w(['STAHL', 'STHAL']),
};

final _original = _w(['ORIGINAL']);

bool _hay(String patron, String nombre) =>
    RegExp(patron, caseSensitive: false).hasMatch(nombre);

// Carros del nombre; "Mercedes (todos)" se vuelve "Mercedes" y sobra si ya salió un modelo.
List<String> carrosDe(String nombre) {
  final r = [
    for (final e in carros.entries)
      if (_hay(e.value, nombre)) e.key.replaceAll(' (todos)', ''),
  ];
  return [for (final c in r) if (!r.any((o) => o.startsWith('$c '))) c];
}

List<String> marcasDe(String nombre) => [
      for (final e in marcasRepuesto.entries)
        if (_hay(e.value, nombre)) e.key,
    ];

bool esOriginal(String nombre) => _hay(_original, nombre);
