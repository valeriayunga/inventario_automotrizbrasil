@echo off
rem Arma Etiquetas.exe (queda en impresora\dist). Se corre en esta compu, no en la de la tienda.
rem Toma la direccion de Supabase y la clave publica (la misma que usa la app) de movil\.env.
cd /d "%~dp0"
python -c "from dotenv import dotenv_values as d; v=d('../movil/.env'); open('config_local.py','w').write('URL = {!r}\nANON = {!r}\n'.format(v['SUPABASE_URL'], v['SUPABASE_ANON_KEY']))"
python -m PyInstaller --onefile --console --name Etiquetas --add-data "logo-vertical.png;." --add-data "logo.webp;." etiquetas.py
