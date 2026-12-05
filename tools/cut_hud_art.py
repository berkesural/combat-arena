"""Kullanıcının HUD/nişangâh çizimini (tools/src/hud_sheet.jpg) oyun parçalarına ayırır.
Çalıştır: python3 tools/cut_hud_art.py
Çıktılar (assets/ui/):
  hud_portrait.png   miğferli kafatası portresi (sağlık paneli)
  hud_scroll.png     parşömen şerit (üstündeki "100 HP" yazısı silinmiş; kalp kalır, sayı oyunda yazılır)
  crosshair_1..6.png altı nişangâh (şeffaf, görünür kalsın diye ters tonda ince hale)
Arka plan koyu kahve + ızgara: açık (krem) ve çok koyu (mürekkep) pikseller kalır, arası saydamlaşır.
"""
from pathlib import Path
import numpy as np
import cv2
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tools" / "src" / "hud_sheet.jpg"
OUT = ROOT / "assets" / "ui"
BG_LUM = 48.0

# kaynak üzerindeki kabaca kutular (x0, y0, x1, y1); içlerinde en büyük parçaların sınırına kırpılır
CROSS = [(1610, 50, 2130, 570), (2170, 60, 2615, 530), (1660, 560, 2090, 970),
         (2190, 540, 2640, 990), (1620, 990, 2120, 1430), (2180, 1020, 2620, 1450)]
PORTRAIT = (100, 560, 606, 1450)
SCROLL = (608, 960, 1490, 1405)
TEXT_BOX = (812, 1050, 1400, 1345)
HEART_BOX = (640, 1040, 822, 1345)      # kalp (mermi panelinde silinir)      # "100 HP" yazısı (kalbin sağı)


def alpha_of(rgb: np.ndarray, light_lo: float = 74.0) -> np.ndarray:
    lum = rgb.mean(2)
    light = np.clip((lum - light_lo) / 30.0, 0, 1)
    dark = np.clip((40.0 - lum) / 18.0, 0, 1)
    return np.maximum(light, dark)


def trim(img: np.ndarray, pad: int = 6) -> np.ndarray:
    ys, xs = np.nonzero(img[:, :, 3] > 8)
    y0, y1 = max(0, ys.min() - pad), min(img.shape[0], ys.max() + pad + 1)
    x0, x1 = max(0, xs.min() - pad), min(img.shape[1], xs.max() + pad + 1)
    return img[y0:y1, x0:x1]


def cut(src: np.ndarray, box, solid: bool = False, light_lo: float = 74.0) -> np.ndarray:
    x0, y0, x1, y1 = box
    rgb = src[y0:y1, x0:x1].astype(np.float32)
    a = alpha_of(rgb, light_lo)
    # ızgara çizgisi kırıntılarını at: küçük bağlı parçaları sil
    m = (a > 0.3).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    keep = np.zeros(n, bool)
    keep[1:] = stats[1:, cv2.CC_STAT_AREA] > 60
    a = a * keep[lab]
    # yarı saydam kenarlarda rengi koru (arka plan kahvesini kenardan temizle)
    out = np.dstack([rgb, a * 255.0])
    return out


def halo(img: np.ndarray) -> np.ndarray:
    """Nişangâh her zeminde okunsun: ters tonda 2-3 px yumuşak hale."""
    a = img[:, :, 3] / 255.0
    lum = (img[:, :, :3].mean(2) * a).sum() / max(1.0, a.sum())
    col = np.array([236, 226, 205.0]) if lum < 90 else np.array([12, 10, 8.0])
    k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9))
    h = cv2.GaussianBlur(cv2.dilate((a * 255).astype(np.uint8), k), (0, 0), 2.0) / 255.0 * (0.75 if lum < 90 else 0.55)
    out_a = a + h * (1 - a)
    rgb = (img[:, :, :3] * a[..., None] + col * (h * (1 - a))[..., None]) / np.maximum(out_a, 1e-4)[..., None]
    return np.dstack([rgb, out_a * 255.0])


def save(img: np.ndarray, name: str, size: int | None = None) -> None:
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA")
    if size:
        s = size / max(im.size)
        im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    im.save(OUT / name, optimize=True)
    print(name, im.size)


def erase(src: np.ndarray, box) -> np.ndarray:
    """Kutudaki mürekkebi siler: inpaint + bulanık zemin + parşömen tanesi, yumuşak kenarlı karışım."""
    fixed = src.copy()
    x0, y0, x1, y1 = box
    region = fixed[y0:y1, x0:x1]
    ink = (region.mean(2) < 165).astype(np.uint8) * 255
    ink = cv2.dilate(ink, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (15, 15)))
    region_bgr = cv2.cvtColor(region, cv2.COLOR_RGB2BGR)
    region_fix = cv2.cvtColor(cv2.inpaint(region_bgr, ink, 9, cv2.INPAINT_TELEA), cv2.COLOR_BGR2RGB).astype(np.float32)
    low = cv2.GaussianBlur(region_fix, (0, 0), 10)
    rng = np.random.default_rng(5)
    grain = cv2.GaussianBlur(rng.normal(0, 1, low.shape[:2]).astype(np.float32), (0, 0), 0.8) * 5.0
    blot = cv2.GaussianBlur(rng.normal(0, 1, low.shape[:2]).astype(np.float32), (0, 0), 18) * 60.0
    patch = low + (grain + blot)[..., None] * np.array([1.0, 0.95, 0.85], np.float32)
    m = np.zeros((y1 - y0, x1 - x0), np.float32)
    m[ink.astype(bool)] = 1.0
    m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (25, 25)))
    m = cv2.GaussianBlur(m, (0, 0), 7)[..., None]
    fixed[y0:y1, x0:x1] = np.clip(region * (1 - m) + patch * m, 0, 255).astype(np.uint8)
    return fixed


def main() -> None:
    src = np.asarray(Image.open(SRC).convert("RGB"))
    fixed = erase(src, TEXT_BOX)                     # yazı silinir, kalp kalır (sağlık)
    plain = erase(fixed, HEART_BOX)                  # kalp de silinir (mermi paneli)
    save(trim(cut(src, PORTRAIT, True)), "hud_portrait.png", 300)
    save(trim(cut(fixed, SCROLL, True)), "hud_scroll.png", 480)
    pl = trim(cut(plain, SCROLL, True))
    edge = 90                                        # sol kenar düz kesik: sağdaki yırtık kenarın aynasıyla değiştir
    pl[:, :edge] = pl[:, -edge:][:, ::-1]
    save(pl, "hud_scroll_plain.png", 480)
    for i, box in enumerate(CROSS):
        save(trim(halo(trim(cut(src, box, False, 100.0), 10)), 2), "crosshair_%d.png" % (i + 1), 128)


if __name__ == "__main__":
    main()
