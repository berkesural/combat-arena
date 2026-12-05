"""Brütalist beton dokusu (kalıp tahtası izli): 512 px, döşenebilir + normal + pürüzlülük.
Çalıştır: python3 tools/gen_concrete.py  (çıktı: assets/textures/concrete*.png)
Bir döşeme 4 m: 8 yatay kalıp tahtası (her biri 0.5 m), tahta ekleri, kalıp bağlantı delikleri, yağmur lekeleri.
"""
from pathlib import Path
import numpy as np
from PIL import Image

N = 512
OUT = Path(__file__).resolve().parent.parent / "assets" / "textures"
rng = np.random.default_rng(23)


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


def main():
    y = np.arange(N)[:, None] * np.ones((1, N))
    x = np.ones((N, 1)) * np.arange(N)[None, :]
    board_h = N // 8
    board = (y // board_h).astype(int)
    base = pnoise(1.6) * 0.55 + pnoise(1.0) * 0.45
    grain = pnoise(1.3, sx=0.12, sy=1.0)               # tahta lifi: yatayda uzun
    height = base * 0.35 + grain * 0.35
    lum = 0.62 + (base - 0.5) * 0.18 + (grain - 0.5) * 0.12
    # tahta başına ton farkı
    tones = rng.uniform(-0.05, 0.05, 8)
    lum += tones[board]
    # tahta ekleri (yatay derz) ve her tahtada rastgele yerde dikey ek
    seam_y = (y % board_h) < 2
    lum[seam_y] -= 0.13
    height[seam_y] -= 0.35
    lip = (y % board_h) == 2
    height[lip] += 0.15
    cuts = rng.integers(0, N, 8)
    seam_x = np.abs(((x - cuts[board]) + N // 2) % N - N // 2) < 1.5
    lum[seam_x] -= 0.08
    height[seam_x] -= 0.25
    # kalıp bağlantı delikleri: 2 m arayla, tahta ortalarında
    for cy in (board_h * 1.5, board_h * 5.5):
        for cx in (N * 0.25, N * 0.75):
            d = np.sqrt(((x - cx + N / 2) % N - N / 2) ** 2 + ((y - cy + N / 2) % N - N / 2) ** 2)
            lum -= 0.32 * np.clip(1.0 - d / 6.0, 0, 1) ** 0.6
            height -= 0.6 * np.clip(1.0 - d / 6.0, 0, 1)
            lum -= 0.06 * np.clip(1.0 - d / 14.0, 0, 1)
    # yağmur lekeleri: üstten inen koyu izler (x'te seyrek, y'de testere dişi -> döşenebilir)
    streak_x = np.clip((pnoise(1.2, sx=1.0, sy=40.0) - 0.55) * 4.0, 0, 1)
    ramp = 1.0 - (y % (N / 2)) / (N / 2)
    lum -= streak_x * ramp ** 1.5 * 0.16
    # ince gözenekler
    pores = rng.random((N, N)) > 0.996
    lum[pores] -= 0.18
    height[pores] -= 0.3
    lum = np.clip(lum, 0.05, 1.0)
    rgb = np.dstack([lum * 236, lum * 232, lum * 222])
    Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).save(OUT / "concrete.png")
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    nrm = np.dstack([-gx * 2.5, -gy * 2.5, np.ones_like(height)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / "concrete_n.png")
    rough = np.clip(0.88 + (0.5 - base) * 0.08 - seam_y * 0.0 + streak_x * ramp * 0.06, 0, 1)
    Image.fromarray((rough * 255).astype(np.uint8)).save(OUT / "concrete_r.png")
    print("ok concrete")


if __name__ == "__main__":
    main()
