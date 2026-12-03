"""Genera los íconos de DR Music Free para Android a partir del logo del escritorio.

Mismo dibujo que mytube-player/desktop/scripts/make_icon.py: nota musical en una rejilla
de 24 unidades (línea 9,18 → 9,6 → 20,4 → 20,16; círculos en 6,18 y 17,16) sobre el
degradado #4DBCF8 → #1B6FB5.

Crea:
- drawable/ic_launcher_background.xml   degradado (ícono adaptativo, Android 8+)
- drawable/ic_launcher_foreground.xml   nota blanca (ícono adaptativo)
- drawable/ic_launcher_monochrome.xml   nota para el ícono temático (Android 13+)
- drawable/ic_stat_music.xml            nota de la notificación
- mipmap-anydpi-v26/ic_launcher.xml     (+ ic_launcher_round.xml)
- mipmap-*/ic_launcher.png              PNG para Android 7 o anterior

Uso: python tool/make_icons.py   (desde la raíz del proyecto; requiere Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw

RES = Path(__file__).resolve().parent.parent / "android" / "app" / "src" / "main" / "res"
TOP, BOTTOM = (0x4D, 0xBC, 0xF8), (0x1B, 0x6F, 0xB5)

# Nota en coordenadas de la rejilla de 24.
LINE = [(9, 18), (9, 6), (20, 4), (20, 16)]
CIRCLES = [(6, 18), (17, 16)]
R, STROKE = 3.2, 2.4


def note_paths(fill: str) -> str:
    line = "M" + " L".join(f"{x},{y}" for x, y in LINE)
    circles = "".join(f"M{cx - R},{cy} a{R},{R} 0 1,0 {2 * R},0 a{R},{R} 0 1,0 {-2 * R},0 " for cx, cy in CIRCLES)
    return (
        f'        <path android:pathData="{line}" android:strokeColor="{fill}" android:strokeWidth="{STROKE}"\n'
        f'            android:strokeLineCap="round" android:strokeLineJoin="round" android:fillColor="#00000000"/>\n'
        f'        <path android:pathData="{circles.strip()}" android:fillColor="{fill}"/>\n'
    )


def vector(size_dp: int, viewport: int, scale: float, cx: float, cy: float, fill: str) -> str:
    # Misma proporción que el escritorio: centro de la nota en (13, 11.5) de la rejilla.
    tx, ty = cx - 13 * scale, cy - 11.5 * scale
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<!-- Generado por tool/make_icons.py (logo de DR Music Free). -->\n'
        f'<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        f'    android:width="{size_dp}dp" android:height="{size_dp}dp"\n'
        f'    android:viewportWidth="{viewport}" android:viewportHeight="{viewport}">\n'
        f'    <group android:translateX="{tx:.3f}" android:translateY="{ty:.3f}"\n'
        f'        android:scaleX="{scale:.4f}" android:scaleY="{scale:.4f}">\n'
        f"{note_paths(fill)}"
        "    </group>\n"
        "</vector>\n"
    )


BACKGROUND = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por tool/make_icons.py: degradado del logo (#4DBCF8 → #1B6FB5). -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient android:type="linear"
                android:startX="0" android:startY="0" android:endX="108" android:endY="108"
                android:startColor="#FF4DBCF8" android:endColor="#FF1B6FB5"/>
        </aapt:attr>
    </path>
</vector>
"""

ADAPTIVE = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_monochrome"/>
</adaptive-icon>
"""


def png(size: int) -> Image.Image:
    """Ícono para Android 7 o anterior: cuadrado redondeado como el del escritorio."""
    s = 1024
    grad = Image.new("RGB", (s, s))
    px = grad.load()
    for y in range(s):
        for x in range(s):
            t = (x + y) / (2 * (s - 1))
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
    mask = Image.new("L", (s, s), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=255)
    icon = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    icon.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(icon)
    k = s * 0.68 / 24
    ox, oy = s * 0.5 - 13 * k, s * 0.5 - 11.5 * k

    def p(x, y):
        return (ox + x * k, oy + y * k)

    w = int(STROKE * k)
    white = (255, 255, 255, 255)
    d.line([p(*pt) for pt in LINE], fill=white, width=w, joint="curve")
    for cx, cy in CIRCLES:
        x, y = p(cx, cy)
        d.ellipse((x - R * k, y - R * k, x + R * k, y + R * k), fill=white)
    for pt in (LINE[0], LINE[-1]):
        x, y = p(*pt)
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=white)
    return icon.resize((size, size), Image.LANCZOS)


def main() -> None:
    drawable = RES / "drawable"
    drawable.mkdir(exist_ok=True)
    (drawable / "ic_launcher_background.xml").write_text(BACKGROUND, encoding="utf-8")
    # Adaptivo: 108 dp, visible ~72 dp; la nota ocupa el 68 % de lo visible, como en el escritorio.
    k = 0.68 * 72 / 24
    (drawable / "ic_launcher_foreground.xml").write_text(vector(108, 108, k, 54, 54, "#FFFFFFFF"), encoding="utf-8")
    # Monocromático: un poco más pequeño para que respire en los íconos temáticos.
    (drawable / "ic_launcher_monochrome.xml").write_text(vector(108, 108, k * 0.9, 54, 54, "#FFFFFFFF"), encoding="utf-8")
    # Notificación: 24 dp, la nota llena casi todo.
    (drawable / "ic_stat_music.xml").write_text(vector(24, 24, 1.0, 12, 12, "#FFFFFFFF"), encoding="utf-8")
    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(ADAPTIVE, encoding="utf-8")
    (anydpi / "ic_launcher_round.xml").write_text(ADAPTIVE, encoding="utf-8")
    for folder, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        out = RES / f"mipmap-{folder}"
        out.mkdir(exist_ok=True)
        img = png(size)
        img.save(out / "ic_launcher.png")
        img.save(out / "ic_launcher_round.png")
    print("íconos generados en", RES)


if __name__ == "__main__":
    main()
