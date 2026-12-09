"""Kenney (CC0) paketlerinden seçilen görselleri oyuna alır: nişangâhlar, arayüz kiti, tuş ikonları, efekt sprite'ları.

Kaynak: kenney.nl'den indirilen zip'lerin açıldığı klasör (repoda değil). İçinde şu alt klasörler beklenir:
  kenney_crosshair-pack, kenney_ui-pack-space-expansion, kenney_input-prompts_1.5,
  kenney_particle-pack, kenney_smoke-particles
Arayüz kiti oyunun koyu demir / bronz paletine yeniden boyanır (gri tonlar bir renk rampasına eşlenir).
Kullanım: python3 tools/import_kenney.py <kaynak klasör>
Gerekenler: Pillow
Sesler ayrı: tools/import_sfx.py (dördüncü argüman aynı klasör).
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
UI = ROOT / "assets" / "ui"
FX = ROOT / "assets" / "textures" / "fx"

# Ayarlardaki sıra: 0 klasik, 1-6 eski çizimler, 7.. Kenney (ad, paketteki numara)
CROSSHAIRS = [("Cross", 16), ("Wide Cross", 24), ("Angled", 36), ("Angled Wide", 38), ("Chevrons", 40),
              ("Ring Dot", 87), ("Brackets", 121), ("Parentheses", 138), ("Diagonal", 145),
              ("Split Ring", 164), ("Pin", 167), ("Circle", 173)]
FIRST_KENNEY_CROSSHAIR = 7

# Arayüz rampası: parlaklık -> renk (Kenney gri paneller: gövde ~0.86, kenar ~0.6, gölge ~0.45)
IRON = (22, 17, 14)
BRONZE = (199, 140, 71)
GOLD = (245, 209, 133)
BLOOD = (110, 22, 12)
STATES = {
    # ad: (gövde, kenar, gölge, alfa çarpanı)
    "normal": ((30, 21, 16), (140, 98, 50), (60, 40, 24), 0.96),
    "hover": ((58, 30, 17), GOLD, (90, 60, 30), 0.98),
    "pressed": ((86, 28, 14), GOLD, (110, 60, 30), 1.0),
    "disabled": ((20, 18, 16), (76, 71, 64), (30, 28, 26), 0.7),
    "panel": ((13, 10, 8), BRONZE, (60, 40, 24), 0.9),
    "tab_on": ((56, 26, 15), GOLD, (90, 60, 30), 0.98),
    "tab_off": ((20, 15, 12), (100, 72, 40), (40, 30, 22), 0.9),
}
KIT = {
    # çıktı adı: (paketteki dosya, durumlar)
    "button": ("PNG/Extra/Default/button_square_depth.png", ["normal", "hover", "pressed", "disabled"]),
    "panel": ("PNG/Extra/Double/panel_glass_notches.png", ["panel"]),
    "tab": ("PNG/Extra/Default/button_square.png", ["tab_on", "tab_off"]),
}
# Tuş ikonları (Kontroller sekmesi): oyundaki ad -> paketteki dosya
KEYS = ["w", "a", "s", "d", "space", "shift", "ctrl", "c", "q", "f", "g", "v", "r", "e", "tab", "escape", "f3",
        "1", "6"]
MOUSE = ["mouse_left", "mouse_right", "mouse_side_forward", "mouse_scroll"]
TEXT = (240, 228, 205)

# Efektler: çıktı adı -> (paketteki dosya, kenar boyu)
PARTICLES = {
    "flash_1": ("scorch_01", 128), "flash_2": ("scorch_02", 128), "flash_3": ("scorch_03", 128),
    "spark_1": ("spark_05", 128), "spark_2": ("spark_06", 128),
    "glow": ("circle_05", 64),
}


def ramp(lum: float, body, edge, shade) -> tuple:
    pts = [(0.0, (0, 0, 0)), (0.42, shade), (0.62, edge), (0.8, body), (1.0, tuple(min(255, c + 8) for c in body))]
    for (a, ca), (b, cb) in zip(pts, pts[1:]):
        if lum <= b:
            t = (lum - a) / (b - a)
            return tuple(int(ca[i] + (cb[i] - ca[i]) * t) for i in range(3))
    return pts[-1][1]


def recolor(src: Path, state: str) -> Image.Image:
    body, edge, shade, am = STATES[state]
    im = Image.open(src).convert("RGBA")
    out = Image.new("RGBA", im.size)
    lut = {}
    px, po = im.load(), out.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            k = (r + g + b) // 3
            if k not in lut:
                lut[k] = ramp(k / 255.0, body, edge, shade)
            po[x, y] = lut[k] + (int(a * am),)
    return out


def tint_white(im: Image.Image, col) -> Image.Image:
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r, g, b, a = px[x, y]
            if a and r > 200 and g > 200 and b > 200:
                px[x, y] = col + (a,)
    return im


def main(src: str) -> None:
    s = Path(src)
    (UI / "kit").mkdir(parents=True, exist_ok=True)
    (UI / "keys").mkdir(parents=True, exist_ok=True)
    FX.mkdir(parents=True, exist_ok=True)
    xdir = next((s / "kenney_crosshair-pack" / "PNG").glob("Outline (2*"))
    for i, (_, num) in enumerate(CROSSHAIRS):
        Image.open(xdir / ("crosshair-%03d.png" % num)).convert("RGBA").save(
            UI / ("crosshair_%d.png" % (FIRST_KENNEY_CROSSHAIR + i)), optimize=True)
    sci = s / "kenney_ui-pack-space-expansion"
    for name, (f, states) in KIT.items():
        for st in states:
            recolor(sci / f, st).save(UI / "kit" / ("%s_%s.png" % (name, st)), optimize=True)
    cursor = tint_white(Image.open(sci / "PNG/Extra/Double/cursor_a.png"), GOLD)
    cursor.save(UI / "kit" / "cursor.png", optimize=True)
    kb = s / "kenney_input-prompts_1.5" / "Keyboard & Mouse" / "Default"
    for k in KEYS:
        tint_white(Image.open(kb / ("keyboard_%s.png" % k)), TEXT).save(UI / "keys" / (k + ".png"), optimize=True)
    for m in MOUSE:
        tint_white(Image.open(kb / (m + ".png")), TEXT).save(UI / "keys" / (m + ".png"), optimize=True)
    pp = s / "kenney_particle-pack" / "PNG (Transparent)"
    for name, (f, side) in PARTICLES.items():
        Image.open(pp / (f + ".png")).convert("RGBA").resize((side, side), Image.LANCZOS).save(FX / (name + ".png"), optimize=True)
    sm = s / "kenney_smoke-particles" / "PNG"
    for i, n in enumerate([0, 2, 4, 5, 6, 8], 1):
        _fit(Image.open(sm / "Explosion" / ("explosion%02d.png" % n)), 128).save(FX / ("boom_%d.png" % i), optimize=True)
    for i, n in enumerate([0, 4, 8, 12, 16, 20], 1):
        _fit(Image.open(sm / "Black smoke" / ("blackSmoke%02d.png" % n)), 128).save(FX / ("smoke_%d.png" % i), optimize=True)
        _fit(Image.open(sm / "White puff" / ("whitePuff%02d.png" % n)), 128).save(FX / ("puff_%d.png" % i), optimize=True)
    print("ok", len(CROSSHAIRS), "nişangâh,", len(KEYS) + len(MOUSE), "tuş, efektler", FX)


def _fit(im: Image.Image, side: int) -> Image.Image:
    """Kare tuvale ortalar (oranı korur) ve küçültür."""
    im = im.convert("RGBA")
    n = max(im.size)
    sq = Image.new("RGBA", (n, n))
    sq.paste(im, ((n - im.size[0]) // 2, (n - im.size[1]) // 2))
    return sq.resize((side, side), Image.LANCZOS)


if __name__ == "__main__":
    main(sys.argv[1])
