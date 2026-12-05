#!/usr/bin/env python3
"""Genera los recursos gráficos del tema GRUB-MINIMO.

Crea en tema/:
  icons/<clase>.png        iconos minimalistas por sistema operativo (32×32), en gris claro
  icons-color/<clase>.png  los mismos iconos con el color de cada sistema
  select_*.png        la «píldora» redondeada que marca la opción elegida
  panel_*.png         panel translúcido detrás de la lista cuando hay imagen de fondo
  noto-sans-*.pf2     fuentes en el formato de GRUB (necesita grub-mkfont)

Solo hace falta volver a ejecutarlo si se cambian los colores o los iconos;
los PNG ya generados vienen dentro del proyecto.

Uso:  python3 herramientas/generar-recursos.py
Necesita Pillow (paquete python3-pil).
"""
from __future__ import annotations

import math
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw

RAIZ = Path(__file__).resolve().parent.parent
TEMA = RAIZ / "tema"
ICONOS = TEMA / "icons"
ICONOS_COLOR = TEMA / "icons-color"

# Colores representativos de cada sistema (algo aclarados para que se vean sobre el
# fondo oscuro). Los que no están aquí (genérico, memtest, juego) quedan en gris.
COLORES = {
    "kubuntu": "#1e8fe1",
    "ubuntu": "#e95420",
    "debian": "#e0245e",
    "fedora": "#51a2da",
    "arch": "#1793d1", "archlinux": "#1793d1",
    "endeavouros": "#8c6be8",
    "manjaro": "#35bf5c",
    "linuxmint": "#87cf3e", "mint": "#87cf3e",
    "opensuse": "#73ba25", "suse": "#73ba25",
    "gnu-linux": "#f5c211", "linux": "#f5c211", "gnu": "#f5c211",
}
# Windows: los cuatro colores de su logotipo, uno por cuadro.
COLORES_WINDOWS = ("#f25022", "#7fba00", "#00a4ef", "#ffb900")

TAM = 32          # tamaño final del icono en píxeles
ESCALA = 8        # sobremuestreo para bordes suaves
COLOR = (214, 218, 226, 255)     # gris muy claro, casi blanco
SELECCION = (34, 37, 45, 255)    # fondo de la opción elegida
RADIO_SELECCION = 10


def lienzo():
    lado = TAM * ESCALA
    img = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img), lado


def u(v: float) -> int:
    """Convierte unidades de 0–32 a píxeles del lienzo sobremuestreado."""
    return round(v * ESCALA)


def guardar(img: Image.Image, nombre: str, *alias: str) -> None:
    final = img.resize((TAM, TAM), Image.LANCZOS)
    for n in (nombre, *alias):
        final.save(ICONOS / f"{n}.png", optimize=True)


def anillo(d, cx, cy, r, grosor, color=COLOR):
    d.ellipse([u(cx - r), u(cy - r), u(cx + r), u(cy + r)], outline=color, width=u(grosor))


def punto(d, cx, cy, r, color=COLOR):
    d.ellipse([u(cx - r), u(cy - r), u(cx + r), u(cy + r)], fill=color)


def borrar_punto(d, cx, cy, r):
    d.ellipse([u(cx - r), u(cy - r), u(cx + r), u(cy + r)], fill=(0, 0, 0, 0))


def cuadro_redondeado(d, x0, y0, x1, y1, r, grosor=None, color=COLOR):
    caja = [u(x0), u(y0), u(x1), u(y1)]
    if grosor is None:
        d.rounded_rectangle(caja, radius=u(r), fill=color)
    else:
        d.rounded_rectangle(caja, radius=u(r), outline=color, width=u(grosor))


# --- Iconos -----------------------------------------------------------------

def icono_windows():
    img, d, _ = lienzo()
    g = 1.6  # separación entre cuadros
    for fx in (0, 1):
        for fy in (0, 1):
            x0 = 5 + fx * (11 + g)
            y0 = 5 + fy * (11 + g)
            cuadro_redondeado(d, x0, y0, x0 + 11 - g / 2, y0 + 11 - g / 2, 1.2)
    guardar(img, "windows")


def circulo_de_amigos(d, centro_punto: bool):
    cx = cy = 16
    r = 9.5
    anillo(d, cx, cy, r, 2.6)
    for ang in (90, 210, 330):
        a = math.radians(ang)
        px, py = cx + r * math.cos(a), cy - r * math.sin(a)
        borrar_punto(d, px, py, 4.6)
        punto(d, px, py, 3.0)
    if centro_punto:
        punto(d, cx, cy, 2.6)


def icono_ubuntu():
    img, d, _ = lienzo()
    circulo_de_amigos(d, centro_punto=False)
    guardar(img, "ubuntu")


def icono_kubuntu():
    img, d, _ = lienzo()
    circulo_de_amigos(d, centro_punto=True)
    guardar(img, "kubuntu")


def icono_linux_generico():
    """Terminal «>_» dentro de un cuadro redondeado: Linux sin logo conocido."""
    img, d, _ = lienzo()
    cuadro_redondeado(d, 4, 6, 28, 26, 4, grosor=2.2)
    d.line([(u(9), u(12)), (u(13.5), u(16)), (u(9), u(20))], fill=COLOR, width=u(2.2), joint="curve")
    d.line([(u(16), u(20.5)), (u(22), u(20.5))], fill=COLOR, width=u(2.2))
    guardar(img, "gnu-linux", "linux", "gnu")


def icono_generico():
    """Monitor simple: cualquier sistema operativo sin icono propio."""
    img, d, _ = lienzo()
    cuadro_redondeado(d, 4, 6, 28, 22, 3, grosor=2.2)
    d.line([(u(16), u(22)), (u(16), u(26))], fill=COLOR, width=u(2.2))
    d.line([(u(11), u(26.5)), (u(21), u(26.5))], fill=COLOR, width=u(2.2))
    guardar(img, "os")


def icono_debian():
    img, d, _ = lienzo()
    cx, cy = 16.5, 16
    puntos = []
    for i in range(0, 520):
        t = i / 520 * 1.85 * 2 * math.pi
        r = 2.2 + 1.55 * t
        puntos.append((u(cx + r * math.cos(t + 2.6)), u(cy - r * math.sin(t + 2.6))))
    d.line(puntos, fill=COLOR, width=u(2.4), joint="curve")
    guardar(img, "debian")


def icono_fedora():
    img, d, _ = lienzo()
    anillo(d, 16, 16, 12, 2.4)
    d.line([(u(14.5), u(24)), (u(14.5), u(13))], fill=COLOR, width=u(2.4))
    d.arc([u(14.5), u(8), u(22.5), u(16)], start=180, end=300, fill=COLOR, width=u(2.4))
    d.line([(u(11), u(16.5)), (u(19), u(16.5))], fill=COLOR, width=u(2.4))
    guardar(img, "fedora")


def icono_arch():
    img, d, _ = lienzo()
    d.polygon([(u(16), u(4)), (u(28), u(28)), (u(16), u(22)), (u(4), u(28))], fill=COLOR)
    d.polygon([(u(16), u(15)), (u(20), u(23)), (u(12), u(23))], fill=(0, 0, 0, 0))
    guardar(img, "arch", "archlinux", "endeavouros")


def icono_manjaro():
    img, d, _ = lienzo()
    d.rectangle([u(5), u(5), u(13), u(27)], fill=COLOR)
    d.rectangle([u(15), u(5), u(27), u(13)], fill=COLOR)
    d.rectangle([u(15), u(15), u(21), u(27)], fill=COLOR)
    d.rectangle([u(23), u(15), u(27), u(27)], fill=COLOR)
    guardar(img, "manjaro")


def icono_mint():
    img, d, _ = lienzo()
    # hoja: dos arcos que se juntan en las puntas
    d.chord([u(4), u(4), u(28), u(28)], start=200, end=340, fill=COLOR)
    hoja = Image.new("RGBA", img.size, (0, 0, 0, 0))
    dh = ImageDraw.Draw(hoja)
    dh.ellipse([u(4), u(-8), u(40), u(28)], fill=COLOR)
    mascara = Image.new("L", img.size, 0)
    ImageDraw.Draw(mascara).ellipse([u(-8), u(4), u(28), u(40)], fill=255)
    img = Image.new("RGBA", img.size, (0, 0, 0, 0))
    img.paste(hoja, (0, 0), mascara)
    d = ImageDraw.Draw(img)
    d.line([(u(7), u(25)), (u(22), u(10))], fill=(0, 0, 0, 0), width=u(1.8))
    guardar(img, "linuxmint", "mint")


def icono_opensuse():
    img, d, _ = lienzo()
    d.arc([u(4), u(6), u(28), u(28)], start=200, end=520, fill=COLOR, width=u(2.6))
    punto(d, 20.5, 13.5, 2.6)
    guardar(img, "opensuse", "suse")


def icono_memtest():
    img, d, _ = lienzo()
    cuadro_redondeado(d, 8, 8, 24, 24, 2.5, grosor=2.2)
    for k in (12, 16, 20):
        for (a, b) in (((k, 3.5), (k, 8)), ((k, 24), (k, 28.5)), ((3.5, k), (8, k)), ((24, k), (28.5, k))):
            d.line([(u(a[0]), u(a[1])), (u(b[0]), u(b[1]))], fill=COLOR, width=u(1.8))
    guardar(img, "memtest")


def icono_juego():
    """Mando de videojuegos, por si una entrada usa --class game o fortnite."""
    img, d, _ = lienzo()
    cuadro_redondeado(d, 3, 9, 29, 24, 7.5, grosor=2.2)
    d.line([(u(9), u(13.5)), (u(9), u(19.5))], fill=COLOR, width=u(2))
    d.line([(u(6), u(16.5)), (u(12), u(16.5))], fill=COLOR, width=u(2))
    punto(d, 21, 14.5, 1.5)
    punto(d, 24, 18, 1.5)
    guardar(img, "game", "gaming", "fortnite")


# --- Píldora de selección ----------------------------------------------------
# Solo piezas izquierda, centro y derecha (sin bordes arriba/abajo): GRUB desplaza
# el texto de la opción elegida hacia abajo tanto como mida el borde superior, así
# que sin borde superior el texto no «salta» al moverse por el menú.
# ALTO_ITEM debe coincidir con item_height de theme.txt.
ALTO_ITEM = 52


def seleccion():
    r = RADIO_SELECCION
    ancho = r * 2 + 1
    big = Image.new("RGBA", (ancho * ESCALA, ALTO_ITEM * ESCALA), (0, 0, 0, 0))
    ImageDraw.Draw(big).rounded_rectangle(
        [0, 0, ancho * ESCALA - 1, ALTO_ITEM * ESCALA - 1], radius=r * ESCALA, fill=SELECCION
    )
    caja = big.resize((ancho, ALTO_ITEM), Image.LANCZOS)
    for viejo in TEMA.glob("select_*.png"):
        viejo.unlink()
    caja.crop((0, 0, r, ALTO_ITEM)).save(TEMA / "select_w.png", optimize=True)
    caja.crop((r, 0, r + 1, ALTO_ITEM)).save(TEMA / "select_c.png", optimize=True)
    caja.crop((r + 1, 0, ancho, ALTO_ITEM)).save(TEMA / "select_e.png", optimize=True)


# --- Fuentes -----------------------------------------------------------------
FUENTE_TTF = Path("/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf")
# Latín con acentos y ñ, comillas, guiones, puntos y flechas.
RANGOS = "0x20-0x7E,0xA0-0x17F,0x2010-0x2027,0x2190-0x2193"


def fuentes():
    if not shutil.which("grub-mkfont") or not FUENTE_TTF.exists():
        print("Aviso: sin grub-mkfont o sin Noto Sans; se conservan las fuentes .pf2 existentes.")
        return
    for tam in (16, 24):
        subprocess.run(["grub-mkfont", "-s", str(tam), "-r", RANGOS,
                        "-o", str(TEMA / f"noto-sans-{tam}.pf2"), str(FUENTE_TTF)], check=True)


# --- Versión a color -----------------------------------------------------------

def hex_rgb(h: str):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def teñir(img: Image.Image, color: str) -> Image.Image:
    """Mismo dibujo (misma transparencia), pintado de un solo color."""
    plano = Image.new("RGBA", img.size, hex_rgb(color) + (255,))
    plano.putalpha(img.getchannel("A"))
    return plano


def teñir_windows(img: Image.Image) -> Image.Image:
    mitad = img.width // 2
    salida = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for i, (x, y) in enumerate(((0, 0), (mitad, 0), (0, mitad), (mitad, mitad))):
        caja = (x, y, x + mitad, y + mitad)
        salida.paste(teñir(img.crop(caja), COLORES_WINDOWS[i]), caja[:2])
    return salida


def iconos_color():
    ICONOS_COLOR.mkdir(parents=True, exist_ok=True)
    for viejo in ICONOS_COLOR.glob("*.png"):
        viejo.unlink()
    for png in sorted(ICONOS.glob("*.png")):
        img = Image.open(png).convert("RGBA")
        if png.stem == "windows":
            img = teñir_windows(img)
        elif png.stem in COLORES:
            img = teñir(img, COLORES[png.stem])
        img.save(ICONOS_COLOR / png.name, optimize=True)


# --- Panel detrás de la lista (solo con imagen de fondo) ------------------------
# Caja de 9 piezas negra semitransparente: deja la imagen a brillo completo y aun así
# el texto se lee.
RADIO_PANEL = 18
OPACIDAD_PANEL = 150  # de 255


def panel():
    r = RADIO_PANEL
    lado = r * 2 + 1
    big = Image.new("RGBA", (lado * ESCALA, lado * ESCALA), (0, 0, 0, 0))
    ImageDraw.Draw(big).rounded_rectangle(
        [0, 0, lado * ESCALA - 1, lado * ESCALA - 1], radius=r * ESCALA, fill=(14, 15, 18, OPACIDAD_PANEL)
    )
    caja = big.resize((lado, lado), Image.LANCZOS)
    for viejo in TEMA.glob("panel_*.png"):
        viejo.unlink()
    piezas = {
        "nw": (0, 0, r, r), "n": (r, 0, r + 1, r), "ne": (r + 1, 0, lado, r),
        "w": (0, r, r, r + 1), "c": (r, r, r + 1, r + 1), "e": (r + 1, r, lado, r + 1),
        "sw": (0, r + 1, r, lado), "s": (r, r + 1, r + 1, lado), "se": (r + 1, r + 1, lado, lado),
    }
    for nombre, recorte in piezas.items():
        caja.crop(recorte).save(TEMA / f"panel_{nombre}.png", optimize=True)


def main() -> None:
    ICONOS.mkdir(parents=True, exist_ok=True)
    for f in (icono_windows, icono_ubuntu, icono_kubuntu, icono_linux_generico, icono_generico,
              icono_debian, icono_fedora, icono_arch, icono_manjaro, icono_mint, icono_opensuse,
              icono_memtest, icono_juego):
        f()
    iconos_color()
    seleccion()
    panel()
    fuentes()
    print(f"Recursos generados en {TEMA}")


if __name__ == "__main__":
    main()
