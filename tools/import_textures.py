"""SpriteCook ile üretilen dokuları ve HUD ikonlarını oyuna hazırlar.

- Dokular: dikiş yerleri yumuşatılır (yarım kaydırılmış kopya kenarlara harmanlanır), 1024 px,
  parlaklıktan normal ve pürüzlülük haritası üretilir -> assets/textures/<ad>.png, <ad>_n.png, <ad>_r.png
- HUD: 2x2 ikon sayfası dörde bölünür, boşluğu kırpılır -> assets/ui/icon_<ad>.png
Kullanım: python3 tools/import_textures.py <indirilen klasör>
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
TEX = {}   # Kolezyum ve Silo Yard dokuları (kum, taş, tuğla, mermer) haritalarla birlikte çıktı; Spillway endüstriyel paketi kullanır
ICONS = ["health", "ammo", "stamina", "laurel"]     # sayfadaki sıra: sol üst, sağ üst, sol alt, sağ alt
SIZE = 1024


def seamless(a, band=0.12):
    """Kenar bandında, yarım kaydırılmış kopyaya geçiş: karşılıklı kenarlar birbirine kavuşur."""
    h, w = a.shape[:2]
    off = np.roll(np.roll(a, h // 2, 0), w // 2, 1)
    def ramp(n):
        x = np.arange(n) / (n - 1)
        d = np.minimum(x, 1 - x) / band          # kenarda 0, band içinde 0..1
        return np.clip(d, 0, 1)
    m = np.minimum.outer(ramp(h), ramp(w))[..., None]
    return a * m + off * (1 - m)


def normal_map(rgb, strength):
    lum = (rgb @ np.array([0.299, 0.587, 0.114])) / 255.0
    gx = (np.roll(lum, -1, 1) - np.roll(lum, 1, 1)) * strength
    gy = (np.roll(lum, -1, 0) - np.roll(lum, 1, 0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(lum)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5) * 255).astype(np.uint8)


def roughness_map(rgb, name):
    """Pürüzlülük: koyu derzler/çukurlar daha mat, açık yüzeyler biraz daha parlak (mermer en parlak)."""
    lum = (rgb @ np.array([0.299, 0.587, 0.114])) / 255.0
    base, span = {"marble": (0.42, 0.25), "sand": (0.95, 0.08)}.get(name, (0.88, 0.2))
    r = base + (0.5 - lum) * span
    return (np.clip(r, 0.05, 1.0) * 255).astype(np.uint8)


def main(src):
    src = Path(src)
    out = ROOT / "assets" / "textures"
    for fname, (name, strength) in TEX.items():
        a = np.asarray(Image.open(src / fname).convert("RGB")).astype(np.float32)
        a = seamless(a)
        im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)
        im.save(out / f"{name}.png", optimize=True)
        rgb = np.asarray(im).astype(np.float32)
        Image.fromarray(normal_map(rgb, strength)).save(out / f"{name}_n.png", optimize=True)
        Image.fromarray(roughness_map(rgb, name)).save(out / f"{name}_r.png", optimize=True)
    ui = ROOT / "assets" / "ui"
    ui.mkdir(exist_ok=True)
    sheet = Image.open(next(src.glob("u*.png"))).convert("RGBA")
    w, h = sheet.size
    for k, name in enumerate(ICONS):
        cell = sheet.crop(((k % 2) * w // 2, (k // 2) * h // 2, (k % 2 + 1) * w // 2, (k // 2 + 1) * h // 2))
        a = np.asarray(cell)
        mask = a[..., 3] > 24
        ys, xs = np.nonzero(mask)
        cell = cell.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
        cell.thumbnail((128, 128), Image.LANCZOS)
        cell.save(ui / f"icon_{name}.png", optimize=True)
    print("tamam")


if __name__ == "__main__":
    main(sys.argv[1])
