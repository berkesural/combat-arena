"""Çizgi roman tarzı patlama dokuları (Nullhusk'taki sarı yıldız patlamalar gibi).
Çalıştır: python3 tools/gen_fx.py  -> assets/textures/fx_boom.png, fx_puff.png
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
rng = np.random.default_rng(31)


def star(n: int, r_out: float, r_in: float, c: float, jitter: float) -> list:
    pts = []
    for i in range(n * 2):
        a = np.pi * i / n + rng.uniform(-0.05, 0.05)
        r = (r_out if i % 2 == 0 else r_in) * (1.0 + rng.uniform(-jitter, jitter))
        pts.append((c + np.cos(a) * r, c + np.sin(a) * r))
    return pts


def boom() -> None:
    S = 512
    c = S / 2
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    outer = star(11, 246, 150, c, 0.08)
    d.polygon(outer, fill=(18, 12, 10, 255))                             # mürekkep dış hat
    d.polygon([(c + (x - c) * 0.93, c + (y - c) * 0.93) for x, y in outer],
              fill=(214, 52, 24, 255))                                   # kırmızı uçlar
    d.polygon([(c + (x - c) * 0.72, c + (y - c) * 0.72) for x, y in star(9, 220, 150, c, 0.1)], fill=(246, 140, 30, 255))
    d.polygon([(c + (x - c) * 0.5, c + (y - c) * 0.5) for x, y in star(8, 210, 160, c, 0.1)], fill=(255, 226, 80, 255))
    d.ellipse((c - 52, c - 52, c + 52, c + 52), fill=(255, 252, 220, 255))
    # çizgi roman yarım ton noktaları (turuncu bölgede)
    for _ in range(260):
        a = rng.uniform(0, 2 * np.pi)
        r = rng.uniform(80, 150)
        x, y = c + np.cos(a) * r, c + np.sin(a) * r
        s = rng.uniform(2.5, 5.0)
        d.ellipse((x - s, y - s, x + s, y + s), fill=(200, 70, 20, 200))
    im = im.filter(ImageFilter.GaussianBlur(0.8))
    im.resize((256, 256), Image.LANCZOS).save(OUT / "fx_boom.png", optimize=True)


def puff() -> None:
    S = 256
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    blobs = [(128 + rng.uniform(-50, 50), 128 + rng.uniform(-40, 40), rng.uniform(42, 70)) for _ in range(7)]
    for x, y, r in blobs:                                                # mürekkep hat
        d.ellipse((x - r - 7, y - r - 7, x + r + 7, y + r + 7), fill=(20, 18, 18, 255))
    for x, y, r in blobs:
        d.ellipse((x - r, y - r, x + r, y + r), fill=(150, 146, 140, 255))
    for x, y, r in blobs:                                                # üstten ışık
        d.ellipse((x - r * 0.75, y - r * 0.95, x + r * 0.55, y + r * 0.35), fill=(206, 202, 194, 255))
    im = im.filter(ImageFilter.GaussianBlur(1.0))
    im.resize((128, 128), Image.LANCZOS).save(OUT / "fx_puff.png", optimize=True)


def blood() -> None:
    """Kan lekeleri (çıkartma): koyu kırmızı ana leke, sıçrama damlaları, akıntı izleri; kenarda koyu
    mürekkep hattı (çizgi roman tonu). Üç çeşit."""
    for k in range(3):
        S = 512
        c = S / 2
        r = np.random.default_rng(70 + k)
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ink = Image.new("L", (S, S), 0)
        di = ImageDraw.Draw(ink)
        blobs = [(c + r.normal(0, 30), c + r.normal(0, 30), r.uniform(40, 85)) for _ in range(6)]
        for _ in range(int(r.integers(14, 24))):                          # sıçrama damlaları
            a = r.uniform(0, 2 * np.pi)
            d = r.uniform(90, 230)
            blobs.append((c + np.cos(a) * d, c + np.sin(a) * d, r.uniform(4, 16) * (1.2 - d / 300)))
        for _ in range(int(r.integers(3, 6))):                            # uzun fırlama izleri
            a = r.uniform(0, 2 * np.pi)
            for t in np.linspace(60, r.uniform(150, 240), 14):
                blobs.append((c + np.cos(a) * t, c + np.sin(a) * t, 9 * (1 - t / 260) + 2))
        for x, y, rr in blobs:
            di.ellipse((x - rr, y - rr, x + rr, y + rr), fill=255)
        ink = ink.filter(ImageFilter.GaussianBlur(2.2)).point(lambda v: 255 if v > 110 else 0)
        edge = ink.filter(ImageFilter.MaxFilter(7))
        body = np.asarray(ink, dtype=np.float32) / 255.0
        outline = np.asarray(edge, dtype=np.float32) / 255.0
        n = np.asarray(Image.fromarray((r.random((64, 64)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC), dtype=np.float32) / 255.0
        rgb = np.zeros((S, S, 3), np.float32)
        col = np.array([0.42, 0.03, 0.03]) * (0.75 + 0.45 * n[..., None])
        rgb[:] = np.array([0.08, 0.01, 0.01])
        rgb = rgb * (1 - body[..., None]) + col * body[..., None]
        alpha = np.maximum(outline * 0.9, body * 0.95)
        arr = np.dstack([rgb * 255, alpha * 255]).clip(0, 255).astype(np.uint8)
        Image.fromarray(arr, "RGBA").resize((256, 256), Image.LANCZOS).save(OUT / f"fx_blood_{k}.png", optimize=True)


if __name__ == "__main__":
    blood()
    boom()
    puff()
    print("ok fx")
