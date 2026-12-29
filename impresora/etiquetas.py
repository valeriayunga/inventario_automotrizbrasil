"""Imprime solas las etiquetas de producto y las hojas de envío que mandan desde el celular o la web.

Va en la compu de la tienda que tiene la impresora térmica 4BARCODE (54 × 27 mm).
Revisa la lista "impresiones" de Supabase cada 3 segundos y le manda cada etiqueta a la
impresora en su propio idioma (TSPL): el código de barras lo dibuja la impresora, por eso
sale nítido, y no pasa por Chrome ni por la ventana de imprimir.

Las hojas de envío (A4) van a la otra impresora (la Epson), por Windows, sin ventana de imprimir.

Uso:  python etiquetas.py          (o Etiquetas.exe, armado con construir.bat)
La primera vez pide el correo y la clave de la app; después recuerda la sesión.
"""
import ctypes
import getpass
import json
import os
import re
import sys
import time
from pathlib import Path

import httpx
import win32print
import win32ui
from PIL import Image, ImageDraw, ImageFont, ImageWin

from config_local import ANON, URL  # lo crea construir.bat desde movil/.env (no va a GitHub)

PUNTOS = 8  # puntos por mm de la impresora (203 dpi)
ANCHO, ALTO = 54 * PUNTOS, 27 * PUNTOS  # 432 × 216 puntos
IZQ, DER, ABAJO = 3 * PUNTOS, 2 * PUNTOS, 2 * PUNTOS  # márgenes de la plantilla de BarTender
CARPETA = Path(getattr(sys, "_MEIPASS", Path(__file__).parent))  # dentro del .exe o junto al .py
LOGO = Image.open(CARPETA / "logo-vertical.png").convert("L")
LOGO_HOJA = Image.open(CARPETA / "logo.webp").convert("L")
SESION = Path(os.environ.get("APPDATA", ".")) / "EtiquetasAutomotriz" / "sesion.json"
AJUSTES = SESION.with_name("ajustes.json")  # {"impresora": "...", "hojas": "...", "giro": 1}
TIENDA, REMITENTE = "AUTOMOTRIZ BRASIL · Loja", "BYRON YUNGA"  # igual que web/src/tienda.js


def fuente(tam):
    for f in ("ariblk.ttf", "arialbd.ttf"):
        try:
            return ImageFont.truetype(f, tam)
        except OSError:
            pass
    return ImageFont.load_default(tam)


def lineas(texto, f, ancho):
    """Parte el texto en renglones que entren en el ancho."""
    out = []
    for w in texto.split():
        if out and f.getlength(out[-1] + " " + w) <= ancho:
            out[-1] += " " + w
        else:
            out.append(w)
    return out


def escribir(d, texto, caja, maximo):
    """Escribe el texto centrado en la caja (x0, y0, x1, y1), con la letra más grande que entre."""
    x0, y0, x1, y1 = caja
    for tam in range(maximo, 9, -2):
        f = fuente(tam)
        rs = lineas(texto.upper(), f, x1 - x0)
        alto = tam * 1.05
        if len(rs) * alto <= y1 - y0 and all(f.getlength(r) <= x1 - x0 for r in rs):
            break
    y = y0 + (y1 - y0 - len(rs) * alto) / 2
    for r in rs:
        d.text(((x0 + x1) / 2, y), r, font=f, fill=0, anchor="ma")
        y += alto


def con_logo(d, img):
    logo = LOGO.resize((round(LOGO.width * (ALTO - ABAJO - 8) / LOGO.height), ALTO - ABAJO - 8))
    img.paste(logo.point(lambda v: 0 if v < 128 else 255), (IZQ, 4))
    return IZQ + logo.width + 10  # donde empieza la parte derecha


def etiquetas(trabajo):
    """Lista de etiquetas (imagen, código de barras) para una fila de "impresiones"."""
    codigo, nombre = trabajo["codigo"], trabajo["nombre"]
    salida = []

    def nueva():
        img = Image.new("L", (ANCHO, ALTO), 255)
        return img, ImageDraw.Draw(img)

    if trabajo["tipo"] == "pequena":  # logo | nombre arriba, barras y código abajo
        img, d = nueva()
        x = con_logo(d, img)
        escribir(d, nombre, (x, 4, ANCHO - DER, 100), 40)
        d.text((x + 12, 150), codigo, font=fuente(40), fill=0)
        salida.append((img, (x + 12, 108, 46, 2)))
    else:  # caja grande: [logo | barras + código grande] y [solo el nombre]
        img, d = nueva()
        x = con_logo(d, img)
        d.text((x + 10, 104), codigo, font=fuente(78), fill=0)
        salida.append((img, (x + 10, 20, 92, 3)))  # bajadas 1.5 mm para que queden centradas
        img, d = nueva()
        escribir(d, nombre, (IZQ, 4, ANCHO - DER, ALTO - ABAJO - 4), 56)
        salida.append((img, None))
    return salida


def tspl(trabajo, ajustes):
    """Comandos TSPL para imprimir el trabajo (copias de cada etiqueta, en orden)."""
    giro, mx, my = ajustes["giro"], ajustes.get("x", 0), ajustes.get("y", 0)  # mx, my: corrimiento en puntos
    datos = b""
    for _ in range(max(1, min(50, trabajo.get("copias") or 1))):
        for img, barras in etiquetas(trabajo):
            movida = Image.new("L", (ANCHO, ALTO), 255)
            movida.paste(img, (mx, 0))  # izquierda/derecha la movemos en el dibujo
            bits = movida.point(lambda v: 255 if v > 128 else 0).convert("1").tobytes()  # 1 = blanco
            datos += f"SIZE 54 mm,27 mm\r\nGAP 2 mm,0\r\nSHIFT {my}\r\nDIRECTION {giro},0\r\nREFERENCE 0,0\r\nCLS\r\n".encode()
            datos += f"BITMAP 0,0,{ANCHO // 8},{ALTO},0,".encode() + bits + b"\r\n"
            if barras:
                x, y, alto, angosto = barras
                datos += f'BARCODE {x + mx},{y},"128",{alto},0,0,{angosto},{angosto},"{trabajo["codigo"]}"\r\n'.encode()
            datos += b"PRINT 1,1\r\n"
    return datos


def cedula(ruc):
    """El RUC de persona (cédula + 001) se muestra sin el 001, igual que la web."""
    return ruc[:10] if re.fullmatch(r"\d{10}001", ruc or "") else (ruc or "")


def hoja_envio(t):
    """Hoja A4 (150 puntos por pulgada) con la etiqueta de envío, igual que la web:
    la grande usa el ancho de la hoja; la chica (t["chica"]) es la misma en 10 cm de ancho, arriba a la izquierda."""
    mm = 150 / 25.4
    hoja = Image.new("L", (round(210 * mm), round(297 * mm)), 255)
    img = hoja.copy()
    d = ImageDraw.Draw(img)
    x, ancho, y = 22 * mm, 166 * mm, 22 * mm

    def bloque(titulo, texto, tam):
        nonlocal y
        d.text((x, y), titulo, font=fuente(26), fill=90)
        y += 40
        f = fuente(tam)
        for renglon in lineas(texto, f, ancho):
            d.text((x, y), renglon, font=f, fill=0)
            y += tam * 1.2
        y += 30

    bloque("PARA", t["nombre"], 74)
    if t.get("ruc"):
        dato = f"RUC {t['ruc']}" if t.get("proveedor") else f"C.I. {cedula(t['ruc'])}"  # proveedor: RUC entero
        d.text((x, y - 20), dato, font=fuente(40), fill=0)
        y += 50
    bloque("DESTINO", t.get("destino") or "—", 68)
    y += 20
    d.line((x, y, x + ancho, y), fill=150, width=3)
    y += 30
    logo = LOGO_HOJA.resize((140, round(LOGO_HOJA.height * 140 / LOGO_HOJA.width)))
    img.paste(logo, (round(x), round(y)))
    d.text((x + 170, y), "REMITENTE", font=fuente(24), fill=90)
    d.text((x + 170, y + 36), REMITENTE, font=fuente(40), fill=0)
    d.text((x + 170, y + 90), TIENDA, font=fuente(28), fill=60)
    if not t.get("chica"):
        return img
    etiqueta = img.crop((0, 0, img.width, round(y + 150)))
    escala = 100 / 210
    hoja.paste(etiqueta.resize((round(etiqueta.width * escala), round(etiqueta.height * escala)), Image.LANCZOS))
    return hoja


def imprimir_hoja(nombre_impresora, img):
    """Manda la imagen a una impresora normal por Windows, lo más grande que entre sin deformarla (A4 o carta)."""
    dc = win32ui.CreateDC()
    dc.CreatePrinterDC(nombre_impresora)
    try:
        ancho, alto = dc.GetDeviceCaps(8), dc.GetDeviceCaps(10)  # HORZRES, VERTRES
        dc.StartDoc("Envio")
        dc.StartPage()
        escala = min(ancho / img.width, alto / img.height)
        ImageWin.Dib(img.convert("RGB")).draw(dc.GetHandleOutput(), (0, 0, round(img.width * escala), round(img.height * escala)))
        dc.EndPage()
        dc.EndDoc()
    finally:
        dc.DeleteDC()


def imprimir(nombre_impresora, datos):
    h = win32print.OpenPrinter(nombre_impresora)
    try:
        win32print.StartDocPrinter(h, 1, ("Etiqueta", None, "RAW"))
        win32print.StartPagePrinter(h)
        win32print.WritePrinter(h, datos)
        win32print.EndPagePrinter(h)
        win32print.EndDocPrinter(h)
    finally:
        win32print.ClosePrinter(h)


def leer(p, defecto):
    try:
        return json.loads(p.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return defecto


def guardar(p, datos):
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(json.dumps(datos), encoding="utf-8")


class Supabase:
    """Lo justo de Supabase: iniciar sesión, leer y borrar filas de "impresiones"."""

    def __init__(self):
        self.http = httpx.Client(timeout=15, headers={"apikey": ANON})
        s = leer(SESION, {})
        if not (s.get("refresh_token") and self._renovar(s["refresh_token"])):
            self._entrar()

    def _token(self, tipo, cuerpo):
        r = self.http.post(f"{URL}/auth/v1/token?grant_type={tipo}", json=cuerpo)
        if r.status_code != 200:
            return False
        s = r.json()
        self.token, self.vence = s["access_token"], time.time() + s["expires_in"] - 60
        guardar(SESION, {"refresh_token": s["refresh_token"]})  # la clave no se guarda, solo la sesión
        return True

    def _renovar(self, refresh):
        return self._token("refresh_token", {"refresh_token": refresh})

    def _entrar(self):
        ventana(9)  # si estaba escondida, se muestra para pedir el correo
        print("Entra con el mismo correo y clave de la app.")
        while not self._token("password", {"email": input("Correo: ").strip(), "password": getpass.getpass("Clave: ")}):
            print("Correo o clave incorrectos, intenta otra vez.")

    def _pedir(self, metodo, ruta):
        if time.time() > self.vence and not self._renovar(leer(SESION, {}).get("refresh_token", "")):
            self._entrar()
        r = self.http.request(metodo, f"{URL}/rest/v1/{ruta}", headers={"Authorization": f"Bearer {self.token}"})
        r.raise_for_status()
        return r.json() if r.content else None

    def pendientes(self):
        return self._pedir("GET", "impresiones?select=*&order=creado")

    def borrar(self, id_):
        self._pedir("DELETE", f"impresiones?id=eq.{id_}")


def elegir_impresora(ajustes, clave, patron, pregunta):
    """La guardada; si no, la única que se llame como el patrón; si no, se pregunta (una sola vez)."""
    nombres = [p[2] for p in win32print.EnumPrinters(win32print.PRINTER_ENUM_LOCAL | win32print.PRINTER_ENUM_CONNECTIONS)]
    if ajustes.get(clave) in nombres:
        return ajustes[clave]
    parecidas = [n for n in nombres if re.search(patron, n, re.I)]
    if len(parecidas) == 1:
        return parecidas[0]
    for i, n in enumerate(nombres, 1):
        print(f"  {i}. {n}")
    return nombres[int(input(f"¿Cuál es la impresora {pregunta}? Escribe el número: ")) - 1]


def ventana(modo):
    """0 = esconder (solo se ve en el Administrador de tareas), 9 = mostrar."""
    ctypes.windll.user32.ShowWindow(ctypes.windll.kernel32.GetConsoleWindow(), modo)


def main():
    ctypes.windll.kernel32.SetConsoleOutputCP(65001)  # tildes y ¿ bien en la ventana negra
    ctypes.windll.kernel32.SetConsoleCP(65001)
    sys.stdout.reconfigure(encoding="utf-8")
    # escondido no se ve si ya está abierto: uno solo, para no imprimir dos veces
    ctypes.windll.kernel32.CreateMutexW(None, False, "EtiquetasAutomotrizBrasil")
    if ctypes.windll.kernel32.GetLastError() == 183:  # ERROR_ALREADY_EXISTS
        print("El programa ya está abierto y funcionando (escondido). Esta ventana se cierra sola.")
        time.sleep(5)
        return
    ajustes = leer(AJUSTES, {})
    ajustes["impresora"] = elegir_impresora(ajustes, "impresora", r"4BARCODE|4B-20", "de etiquetas (la térmica)")
    ajustes["hojas"] = elegir_impresora(ajustes, "hojas", r"EPSON", "de hojas para envíos (la Epson)")
    ajustes.setdefault("giro", 1)
    guardar(AJUSTES, ajustes)
    print(f"Etiquetas: {ajustes['impresora']}\nHojas de envío: {ajustes['hojas']}")
    if getattr(sys, "frozen", False):  # que se abra solo al prender la compu (minimizado, sin preguntas)
        inicio = Path(os.environ["APPDATA"]) / "Microsoft/Windows/Start Menu/Programs/Startup/Etiquetas.bat"
        inicio.write_text(f'start "" /min "{sys.executable}" --inicio\n', encoding="utf-8")

    # la prueba solo la primera vez (o con --prueba); después ya queda acomodada y no pregunta nada
    if ("x" not in ajustes or "--prueba" in sys.argv) and input("¿Imprimir una etiqueta de prueba? (s/n): ").strip().lower() == "s":
        while True:
            prueba = {"tipo": "pequena", "codigo": "01467", "nombre": "RULIMAN CAUCHO CARDAN 1721", "copias": 1}
            imprimir(ajustes["impresora"], tspl(prueba, ajustes))
            if input("¿Salió derecha? (s/n): ").strip().lower() == "n":
                ajustes["giro"] = 1 - ajustes["giro"]  # la voltea de cabeza
                print("La volteo y la imprimo otra vez.")
            else:
                print("Mirando la etiqueta con el nombre derecho, ¿hacia dónde muevo el dibujo?")
                mover = input("  a = arriba, b = abajo, i = izquierda, d = derecha (1 mm cada letra, ej: aa). Enter si ya está bien: ")
                mover = mover.strip().lower()
                if not mover:
                    break
                for letra in mover:  # 8 puntos = 1 mm
                    ajustes["x"] = ajustes.get("x", 0) + {"i": -8, "d": 8}.get(letra, 0)
                    ajustes["y"] = ajustes.get("y", 0) + {"a": -8, "b": 8}.get(letra, 0)
                print("La muevo y la imprimo otra vez. (Si se fue al lado contrario, escribe la letra contraria.)")
            guardar(AJUSTES, ajustes)
    ajustes.setdefault("x", 0)
    ajustes.setdefault("y", 0)
    guardar(AJUSTES, ajustes)

    while True:
        try:
            db = Supabase()
            break
        except httpx.HTTPError:  # al prender la compu el internet tarda en llegar
            print("Sin internet todavía. Reintento en 10 s.")
            time.sleep(10)
    print("Listo. Esperando etiquetas...")
    ventana(0)  # sigue funcionando escondido; se cierra desde el Administrador de tareas
    while True:
        try:
            for t in db.pendientes():
                if t["tipo"] == "envio":
                    imprimir_hoja(ajustes["hojas"], hoja_envio(t))
                    db.borrar(t["id"])
                    print(f"{time.strftime('%H:%M')}  Envío {'pequeño' if t.get('chica') else 'grande'} impreso: {t['nombre']} → {t.get('destino') or ''}")
                    continue
                imprimir(ajustes["impresora"], tspl(t, ajustes))
                db.borrar(t["id"])
                print(f"{time.strftime('%H:%M')}  Impresa: {t['codigo']} {t['nombre']} ×{t.get('copias') or 1}")
        except Exception as e:  # sin internet o impresora apagada: se reintenta sola
            print(f"{time.strftime('%H:%M')}  No se pudo ({e.__class__.__name__}: {e}). Reintento en 10 s.")
            time.sleep(10)
        time.sleep(3)


if __name__ == "__main__":
    main()
