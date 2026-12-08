"""Retro dokular: 128 px, döşenebilir (kum, taş blok, tuğla, ahşap) + normal haritaları.
Çalıştır: python3 tools/gen_textures.py  (çıktı: assets/textures/)"""
import numpy as np
from PIL import Image

N = 128
rng = np.random.default_rng(7)
OUT = "assets/textures/"


def noise(scale, octaves=4):
    out = np.zeros((N, N))
    amp = 1.0
    for o in range(octaves):
        s = max(1, scale // (2 ** o))
        g = rng.random((N // s + 1, N // s + 1))
        g[-1, :] = g[0, :]
        g[:, -1] = g[:, 0]
        img = Image.fromarray((g * 255).astype(np.uint8)).resize((N + s, N + s), Image.BICUBIC)
        out += np.asarray(img, dtype=float)[:N, :N] / 255.0 * amp
        amp *= 0.5
    return out / out.max()


def save(name, rgb, height):
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(OUT + name + ".png")
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    nrm = np.dstack([-gx * 2.0, -gy * 2.0, np.ones_like(height)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT + name + "_n.png")


def tint(h, dark, light):
    d = np.array(dark, float)
    l = np.array(light, float)
    return d + (l - d) * h[..., None]


def blocks(bw, bh, offset, mortar, base_dark, base_light):
    h = noise(32) * 0.35 + noise(8) * 0.25
    rgb = tint(h, base_dark, base_light)
    height = h.copy()
    y = np.arange(N)[:, None]
    x = np.arange(N)[None, :]
    row = y // bh
    xs = (x + (row % 2) * offset) % N
    joint = ((y % bh) < mortar) | ((xs % bw) < mortar)
    # blok başına ton farkı
    bid = (row * 31 + xs // bw * 7) % 13
    rgb *= (0.86 + bid[..., None] / 13.0 * 0.22)
    rgb[joint] = rgb[joint] * 0.45
    height[joint] = 0.0
    return rgb, height


h = noise(16) * 0.6 + noise(4) * 0.4
# SpriteCook dokusu var (tools/import_textures.py): save("sand", tint(h, (120, 92, 58), (196, 160, 110)), h)
rgb, hh = blocks(64, 32, 32, 3, (92, 84, 72), (168, 152, 128))
# SpriteCook dokusu var (tools/import_textures.py): save("stone", rgb, hh)
rgb, hh = blocks(32, 16, 16, 2, (88, 46, 32), (150, 82, 56))
# SpriteCook dokusu var (tools/import_textures.py): save("brick", rgb, hh)
g = noise(64, 2)
stripes = (np.sin(np.arange(N)[None, :] * 0.35 + g * 6) * 0.5 + 0.5)
h = stripes * 0.6 + noise(8) * 0.4
# ahşap dokusu artık kullanılmıyor (Kolezyum ile çıktı): save("wood", tint(h, (60, 38, 22), (122, 82, 48)), h)
print("ok")
