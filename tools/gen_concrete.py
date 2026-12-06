"""Brütalist beton dokuları, 1024 px, döşenebilir + normal + pürüzlülük.
Çalıştır: python3 tools/gen_concrete.py  (çıktı: assets/textures/concrete*.png, concrete_floor*.png)

concrete: kalıp tahtası izli duvar betonu. Bir döşeme 4 m: 8 yatay tahta (0.5 m), tahta lifi ve budak izleri,
  tahta ekleri, 2 m arayla kalıp bağlantı delikleri (kenarı ezik), hava boşlukları (bug hole), agrega
  noktaları, yağmur akıntıları ve kireç çiçeklenmesi, sıcak/soğuk ton lekeleri.
concrete_floor: perdahlı zemin betonu. Döşeme kenarında derz (4 m'de bir), mala izleri, ince kılcal
  çatlaklar, yağ/su lekeleri, aşınmış yürüme izleri.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N = 1024
OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
rng = np.random.default_rng(23)
Y = np.arange(N)[:, None] * np.ones((1, N))
X = np.ones((N, 1)) * np.arange(N)[None, :]


def pnoise(beta, sx=1.0, sy=1.0):
    """Döşenebilir (periyodik) gürültü: 1/f^beta genlikli rastgele fazlar. sx/sy: yönlü uzatma."""
    fy = np.fft.fftfreq(N)[:, None] * sy
    fx = np.fft.rfftfreq(N)[None, :] * sx
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = 1.0 / f ** beta
    amp[0, 0] = 0.0
    spec = amp * np.exp(2j * np.pi * rng.random(amp.shape))
    x = np.fft.irfft2(spec, s=(N, N))
    return (x - x.min()) / (x.max() - x.min())


def wrap_d(cx, cy):
    """Döşenebilir uzaklık (kenardan taşan izler karşı kenarda devam eder)."""
    dx = (X - cx + N / 2) % N - N / 2
    dy = (Y - cy + N / 2) % N - N / 2
    return dx, dy


def specks(count, rmin, rmax):
    """Agrega / hava boşluğu: küçük dairesel çukurlar. (maske, derinlik) döner."""
    depth = np.zeros((N, N))
    for _ in range(count):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(rmin, rmax)
        dx, dy = wrap_d(cx, cy)
        d = np.sqrt(dx * dx + dy * dy)
        np.maximum(depth, np.clip(1.0 - d / r, 0, 1) ** 0.7, out=depth)
    return depth


def save_set(name, lum, tint, height, rough, nstrength):
    lum = np.clip(lum, 0.04, 1.0)
    rgb = np.dstack([lum * tint[..., 0], lum * tint[..., 1], lum * tint[..., 2]])
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(OUT / f"{name}.png", optimize=True)
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    nrm = np.dstack([-gx * nstrength, -gy * nstrength, np.ones_like(height)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / f"{name}_n.png", optimize=True)
    Image.fromarray((np.clip(rough, 0, 1) * 255).astype(np.uint8)).save(OUT / f"{name}_r.png", optimize=True)


def tint_field(warm, cool):
    """Hafif sıcak/soğuk ton lekeleri: gri beton tek düze görünmesin."""
    t = pnoise(2.2)
    w = np.array(warm)[None, None, :]
    c = np.array(cool)[None, None, :]
    return c + (w - c) * t[..., None]


def wall():
    board_h = N // 8
    board = (Y // board_h).astype(int)
    base = pnoise(1.7) * 0.55 + pnoise(1.0) * 0.45
    # tahta lifi: her tahtada farklı fazlı, yatayda uzun lifler + budak izleri
    grain = pnoise(1.25, sx=0.08, sy=1.0)
    fine = pnoise(0.8, sx=0.05, sy=1.0)
    height = base * 0.25 + grain * 0.35 + fine * 0.12
    lum = 0.6 + (base - 0.5) * 0.2 + (grain - 0.5) * 0.11 + (fine - 0.5) * 0.05
    for _ in range(10):
        cx, cy = rng.uniform(0, N, 2)
        dx, dy = wrap_d(cx, cy)
        d = np.sqrt((dx / 2.6) ** 2 + dy ** 2)
        ring = np.sin(d * 0.9) * np.clip(1 - d / 22, 0, 1)
        height += ring * 0.08
        lum += ring * 0.025 - np.clip(1 - d / 7, 0, 1) * 0.05
    tones = rng.uniform(-0.055, 0.055, 8)
    lum += tones[board]
    # tahta ekleri, harç sızıntısı dudağı ve dikey ekler
    yb = Y % board_h
    seam_y = yb < 3
    lum[seam_y] -= 0.12
    height[seam_y] -= 0.4
    lip = (yb >= 3) & (yb < 6)
    height[lip] += 0.18
    lum[lip] += 0.03
    cuts = rng.integers(0, N, 8)
    seam_x = np.abs(((X - cuts[board]) + N // 2) % N - N // 2) < 2.0
    lum[seam_x] -= 0.07
    height[seam_x] -= 0.25
    # kalıp bağlantı delikleri: koni çukur + ezik kenar halkası
    for cy in (board_h * 1.5, board_h * 5.5):
        for cx in (N * 0.25, N * 0.75):
            dx, dy = wrap_d(cx, cy)
            d = np.sqrt(dx * dx + dy * dy)
            lum -= 0.38 * np.clip(1.0 - d / 11.0, 0, 1) ** 0.6
            height -= 0.9 * np.clip(1.0 - d / 11.0, 0, 1)
            height += 0.12 * np.exp(-((d - 15) / 3.0) ** 2)
            lum -= 0.07 * np.clip(1.0 - d / 30.0, 0, 1)
            # delikten aşağı akan pas/kir izi
            run = np.clip(1 - np.abs(dx) / 4.0, 0, 1) * np.clip((dy) / 120.0, 0, 1) * (dy > 0) * np.exp(-dy / 140.0)
            lum -= run * 0.12
    # hava boşlukları ve agrega
    holes = specks(900, 1.2, 3.8)
    lum -= holes * 0.17
    height -= holes * 0.5
    agg = specks(1500, 0.8, 2.0)
    lum += agg * 0.06 * (rng.random() - 0.3)
    # yağmur akıntıları (üstten inen, testere dişi -> döşenebilir) ve kireç çiçeklenmesi
    streak = np.clip((pnoise(1.2, sx=1.0, sy=50.0) - 0.55) * 4.0, 0, 1)
    ramp = 1.0 - (Y % (N / 2)) / (N / 2)
    lum -= streak * ramp ** 1.4 * 0.17
    bloom = np.clip((pnoise(1.9) - 0.68) * 5.0, 0, 1) * np.clip((pnoise(0.9) - 0.4) * 2, 0, 1)
    lum += bloom * 0.1
    tint = tint_field((240, 232, 216), (220, 226, 230))
    rough = 0.86 + (0.5 - base) * 0.08 + streak * ramp * 0.07 - bloom * 0.05 + holes * 0.1
    save_set("concrete", lum, tint, height, rough, 3.0)


def floor():
    base = pnoise(1.8) * 0.6 + pnoise(1.1) * 0.4
    height = base * 0.15
    lum = 0.58 + (base - 0.5) * 0.16
    # mala izleri: üst üste binen yay süpürmeleri
    for _ in range(70):
        cx, cy = rng.uniform(0, N, 2)
        r = rng.uniform(60, 170)
        dx, dy = wrap_d(cx, cy)
        d = np.sqrt(dx * dx + dy * dy)
        band = np.exp(-((d - r) / rng.uniform(10, 22)) ** 2) * (dy > -r * rng.uniform(0.2, 0.7))
        lum += band * rng.uniform(-0.014, 0.014)
        height += band * 0.03
    # derz: döşemenin kenarı (4 m'de bir) testere kesiği
    joint = ((X % N) < 3) | ((Y % N) < 3)
    lum[joint] -= 0.22
    height[joint] -= 0.8
    # kılcal çatlaklar: rastgele yürüyüş
    crack = np.zeros((N, N))
    for _ in range(9):
        x, y = rng.uniform(0, N, 2)
        a = rng.uniform(0, 2 * np.pi)
        for _ in range(int(rng.integers(120, 380))):
            a += rng.normal(0, 0.25)
            x, y = (x + np.cos(a) * 1.5) % N, (y + np.sin(a) * 1.5) % N
            crack[int(y), int(x)] = 1.0
    crack = np.maximum(crack, np.roll(crack, 1, 0) * 0.6)
    lum -= crack * 0.12
    height -= crack * 0.4
    # yağ ve su lekeleri, yürüme aşınması
    stain = np.clip((pnoise(2.0) - 0.6) * 3.5, 0, 1)
    lum -= stain * 0.09
    wear = np.clip((pnoise(1.5, sx=0.3, sy=1.0) - 0.55) * 3, 0, 1)
    lum += wear * 0.04
    holes = specks(700, 0.8, 2.6)
    lum -= holes * 0.18
    height -= holes * 0.35
    tint = tint_field((232, 226, 214), (214, 218, 220))
    rough = 0.8 + (0.5 - base) * 0.1 - stain * 0.35 - wear * 0.1 + joint * 0.1
    save_set("concrete_floor", lum, tint, height, rough, 2.4)


if __name__ == "__main__":
    wall()
    floor()
    print("ok concrete")
