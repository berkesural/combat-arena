"""Silah, doldurma ve kanca sesleri (sentez, katmanlı): python3 tools/gen_weapon_sfx.py -> assets/audio/*.wav
Atış = keskin çatlama + gövde (süzülmüş gürültü) + alçak darbe + taş arena yankısı.
Mekanik sesler = uyumsuz frekanslı sönümlü sinüsler (metal) + kısa geçişler + sürtünme gürültüsü.
Gerekenler: pip install numpy scipy
"""
import wave
from pathlib import Path
import numpy as np
import sys as _sys
_sys.path.insert(0, str(__import__('pathlib').Path(__file__).resolve().parent))
from import_sfx import IMPORTED, RETIRED
from scipy.signal import butter, lfilter, fftconvolve

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(11)


def n_(d):
    return int(SR * d)


def noise(d):
    return rng.uniform(-1, 1, n_(d))


def env(d, a, dec):
    t = np.arange(n_(d)) / SR
    return np.minimum(1.0, t / max(a, 1e-5)) * np.exp(-t / dec)


def filt(x, lo=None, hi=None, order=2):
    if lo and hi:
        b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], "band")
    elif lo:
        b, a = butter(order, lo / (SR / 2), "high")
    else:
        b, a = butter(order, hi / (SR / 2), "low")
    return lfilter(b, a, x)


def sweep(f0, f1, d):
    f = np.geomspace(f0, f1, n_(d))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def mix(length, *parts):
    out = np.zeros(n_(length))
    for t0, x in parts:
        i = n_(t0)
        k = min(len(x), len(out) - i)
        if k > 0:
            out[i:i + k] += x[:k]
    return out


def metal(freqs, d, dec, amp=1.0, transient=0.3):
    t = np.arange(n_(d)) / SR
    x = np.zeros_like(t)
    for k, f in enumerate(freqs):
        x += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / (dec / (1 + 0.4 * k))) / (1 + 0.3 * k)
    x += filt(noise(d), lo=2000) * env(d, 0.0003, 0.002) * transient * 3
    return x * amp


def click(f=3000, d=0.04, dec=0.006, amp=1.0):
    return metal([f, f * 1.47, f * 2.13], d, dec, amp, 0.6)


def reverb(x, length=1.2, dec=0.4, lp=3500, wet=0.3):
    ir = rng.normal(0, 1, n_(length)) * np.exp(-np.arange(n_(length)) / SR / dec)
    for t0, g in ((0.031, 0.5), (0.057, 0.35), (0.093, 0.25)):    # taş duvarlardan erken yansımalar
        ir[n_(t0)] += g * 40
    ir = filt(ir, hi=lp)
    ir /= np.abs(ir).sum() ** 0.5 * 40
    y = fftconvolve(x, ir)[: len(x) + n_(length)]
    out = np.zeros(len(y))
    out[: len(x)] = x
    return out + y * wet / (np.abs(y).max() + 1e-9) * np.abs(x).max()


def shot(crack=1.0, body_dec=0.06, body_lp=4500, thump_f=110, thump_dec=0.08, tail=0.5, tail_dec=0.45, d=1.6):
    c = filt(noise(0.03), lo=1800) * env(0.03, 0.0002, 0.004) * crack * 1.4
    b = filt(noise(0.5), hi=body_lp) * env(0.5, 0.0008, body_dec)
    th = sweep(thump_f, thump_f * 0.35, 0.4) * env(0.4, 0.001, thump_dec) * 1.3
    x = mix(0.6, (0, c), (0, b), (0, th))
    x = np.tanh(x * 2.2) / np.tanh(2.2)
    return reverb(np.concatenate([x, np.zeros(n_(d - 0.6))]), dec=tail_dec, wet=tail)[: n_(d)]


def save(name, x, gain=0.9, fade=0.02):
    if name in IMPORTED or name in RETIRED:   # hazır paketten gelen ya da çıkmış ses: yazma
        return
    x = np.asarray(x, float)
    k = n_(fade)
    if len(x) > k:
        x[-k:] *= np.linspace(1, 0, k)
    x = x / (np.abs(x).max() + 1e-9) * gain
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def tinkles(count, d, start=0.0, spread=0.25):
    parts = []
    for i in range(count):
        t0 = start + rng.uniform(0, spread)
        f = rng.uniform(3200, 5200)
        parts.append((t0, metal([f, f * 1.73, f * 2.41], 0.12, 0.025, rng.uniform(0.4, 0.8), 0.2)))
        parts.append((t0 + rng.uniform(0.06, 0.12), metal([f * 1.05, f * 1.8], 0.08, 0.015, 0.3, 0.1)))   # sekme
    return mix(d, *parts)


def scrape(d, lo, hi, amp=0.5):
    x = filt(noise(d), lo, hi) * np.sin(np.linspace(0, np.pi, n_(d))) ** 1.5
    return x * (0.6 + 0.4 * np.sin(np.linspace(0, 40 * d * np.pi, n_(d)))) * amp


def ratchet(count, d, start=0.0, accel=1.0, f=2600, amp=0.6):
    parts, t = [], start
    gap = d / count
    for i in range(count):
        parts.append((t, click(f * rng.uniform(0.93, 1.07), 0.03, 0.004, amp)))
        t += gap * (accel ** -i)
    return mix(t + 0.05, *parts)


def main():
    # --- atışlar
    luger = shot(crack=1.0, body_dec=0.045, body_lp=5500, thump_f=130, thump_dec=0.06, tail=0.32, tail_dec=0.35)
    luger += mix(len(luger) / SR, (0.035, click(2800, 0.05, 0.008, 0.25)), (0.085, click(3300, 0.05, 0.006, 0.2)))
    save("fire_luger", luger)
    rev = shot(crack=1.1, body_dec=0.08, body_lp=4200, thump_f=95, thump_dec=0.1, tail=0.45, tail_dec=0.5)
    save("fire_revolver", rev)
    save("fire_contender", shot(crack=1.4, body_dec=0.11, body_lp=5000, thump_f=75, thump_dec=0.14, tail=0.6, tail_dec=0.65, d=2.0))
    sg = shot(crack=0.7, body_dec=0.14, body_lp=2600, thump_f=62, thump_dec=0.16, tail=0.65, tail_dec=0.6, d=2.0)
    save("fire_shotgun", sg)
    # tekerlekli kilit: çark vızlar, barut tutuşur, sonra kara barut gümlemesi ve çıtırtı
    wheel = filt(noise(0.09), 1500, 6000) * (0.5 + 0.5 * np.sign(np.sin(np.linspace(0, 2 * np.pi * 38, n_(0.09))))) * 0.35
    boom = shot(crack=0.6, body_dec=0.22, body_lp=1800, thump_f=55, thump_dec=0.2, tail=0.7, tail_dec=0.8, d=2.2)
    crackle = mix(0.5, *[(rng.uniform(0.05, 0.45), filt(noise(0.006), lo=3000) * rng.uniform(0.1, 0.25)) for _ in range(30)])
    save("fire_rifle", mix(2.4, (0, wheel), (0.07, boom), (0.1, crackle)))
    # arbalet: kiriş tıngırtısı (Karplus-Strong) + gövde tokluğu + ok vızıltısı
    N = int(SR / 98)
    buf = rng.uniform(-1, 1, N)
    ks = np.zeros(n_(0.6))
    for i in range(len(ks)):
        ks[i] = buf[i % N]
        buf[i % N] = 0.996 * 0.5 * (buf[i % N] + buf[(i + 1) % N])
    thunk = sweep(180, 70, 0.15) * env(0.15, 0.001, 0.03)
    whoosh = filt(noise(0.35), 800, 3000) * np.sin(np.linspace(0, np.pi, n_(0.35))) ** 2 * 0.4
    save("fire_crossbow", mix(0.8, (0, ks * env(0.6, 0.001, 0.18) * 0.8), (0, thunk), (0.02, whoosh), (0, click(2200, 0.04, 0.005, 0.5))))
    # --- doldurma parçaları
    save("mag_out", mix(0.35, (0, click(2600, 0.05, 0.006)), (0.02, scrape(0.12, 1500, 5000, 0.4)), (0.18, metal([900, 1500, 2300], 0.15, 0.03, 0.5))), 0.7)
    save("mag_in", mix(0.3, (0, scrape(0.06, 1500, 5000, 0.3)), (0.06, sweep(220, 120, 0.08) * env(0.08, 0.001, 0.02)), (0.06, click(2900, 0.06, 0.009, 1.0))), 0.8)
    save("toggle", mix(0.35, (0, click(3100, 0.05, 0.007)), (0.03, scrape(0.07, 2000, 6000, 0.3)), (0.11, click(2500, 0.06, 0.01, 1.1))), 0.8)
    save("cyl_open", mix(0.5, (0, click(2700, 0.05, 0.007)), (0.04, ratchet(9, 0.3, accel=0.93, f=3600, amp=0.35))), 0.7)
    save("cyl_close", mix(0.25, (0, click(2400, 0.07, 0.012, 1.2)), (0.01, sweep(300, 150, 0.06) * env(0.06, 0.001, 0.015))), 0.8)
    save("shells_drop", mix(0.8, (0, tinkles(6, 0.8, 0.0, 0.3))), 0.6)
    save("shell_in", mix(0.2, (0, scrape(0.05, 2500, 7000, 0.3)), (0.045, click(3400, 0.05, 0.006, 0.8))), 0.6)
    save("break_open", mix(0.35, (0, click(1900, 0.08, 0.015, 1.0)), (0.02, metal([620, 1050, 1640], 0.25, 0.05, 0.6))), 0.8)
    save("shell_eject", mix(0.7, (0, click(3000, 0.04, 0.005, 0.6)), (0.05, tinkles(1, 0.6, 0.15, 0.1))), 0.6)
    save("break_close", mix(0.3, (0, click(2100, 0.08, 0.014, 1.3)), (0, sweep(260, 120, 0.08) * env(0.08, 0.001, 0.02))), 0.85)
    save("ram", mix(0.45, (0, scrape(0.3, 900, 3500, 0.6)), (0.3, metal([1200, 2050], 0.12, 0.02, 0.6))), 0.6)
    save("wind", ratchet(10, 0.42, accel=1.03, f=2300, amp=0.6), 0.6)
    lever = scrape(0.28, 300, 1400, 0.5) * (0.7 + 0.3 * np.sign(np.sin(np.linspace(0, 2 * np.pi * 22, n_(0.28)))))
    save("lever", mix(0.4, (0, lever), (0.27, click(2000, 0.06, 0.01, 0.9))), 0.7)
    save("cock", mix(0.45, (0, filt(noise(0.25), 200, 900) * np.linspace(0.2, 1, n_(0.25)) * 0.4), (0.25, click(2600, 0.07, 0.01, 1.2)),
                     (0.25, sweep(140, 90, 0.15) * env(0.15, 0.001, 0.05) * 0.5)), 0.75)
    save("bolt_in", mix(0.3, (0, scrape(0.14, 600, 2500, 0.4)), (0.13, sweep(400, 250, 0.05) * env(0.05, 0.001, 0.012))), 0.6)
    save("draw", mix(0.35, (0, filt(noise(0.2), 600, 4000) * np.sin(np.linspace(0, np.pi, n_(0.2))) * 0.4), (0.17, click(2800, 0.05, 0.008, 0.8))), 0.55)
    # --- kanca
    chain = ratchet(14, 0.3, accel=0.97, f=1800, amp=0.35)
    pneu = filt(noise(0.12), 200, 2500) * env(0.12, 0.001, 0.03) + sweep(140, 60, 0.12) * env(0.12, 0.001, 0.04)
    save("grapple_fire", mix(0.5, (0, pneu), (0.03, chain)), 0.75)
    save("grapple_hit", reverb(mix(0.6, (0, metal([610, 1170, 1730, 2390], 0.55, 0.12, 1.0, 0.6)),
                                   (0, sweep(160, 70, 0.1) * env(0.1, 0.001, 0.03))), length=0.8, dec=0.3, wet=0.25), 0.8)
    save("grapple_release", mix(0.4, (0, click(2400, 0.05, 0.008, 0.8)), (0.02, filt(noise(0.3), 400, 2500) * np.sin(np.linspace(0, np.pi, n_(0.3))) ** 2 * 0.4)), 0.6)
    # --- öldürme onayı: alçak gümleme + parlak metal çınlama + hava süpürmesi (rng sırası korunsun diye en sonda)
    boom = mix(0.5, (0, sweep(90, 38, 0.5) * env(0.5, 0.002, 0.16) * 1.2), (0, filt(noise(0.4), hi=500) * env(0.4, 0.001, 0.08) * 0.8))
    ping = metal([1320, 1980, 2970, 3960], 0.9, 0.35, 0.55, 0.2)
    swoosh = filt(noise(0.35), 1200, 6000) * np.sin(np.linspace(0, np.pi, n_(0.35))) ** 3 * 0.35
    save("kill", reverb(mix(1.1, (0, boom), (0.005, ping), (0, swoosh)), length=1.0, dec=0.35, wet=0.3), 0.85)
    # --- kenara tırmanma: el kenara çarpar (tok vuruş + kumaş/sürtünme)
    slap = filt(noise(0.08), 300, 3000) * env(0.08, 0.0005, 0.015) + sweep(180, 90, 0.08) * env(0.08, 0.001, 0.025) * 0.8
    cloth = filt(noise(0.3), 500, 3500) * np.sin(np.linspace(0, np.pi, n_(0.3))) ** 2 * 0.3
    save("mantle", mix(0.45, (0, slap), (0.06, cloth), (0.2, slap * 0.5)), 0.7)
    # --- tekme (kick boost): bot darbesi + kumaş savrulması
    whoosh = filt(noise(0.25), 400, 2500) * np.sin(np.linspace(0, np.pi, n_(0.25))) ** 2 * 0.5
    thud = mix(0.3, (0, sweep(140, 55, 0.3) * env(0.3, 0.001, 0.05)), (0, filt(noise(0.06), 200, 2500) * env(0.06, 0.0005, 0.012) * 1.2))
    save("kick", mix(0.5, (0, whoosh), (0.09, thud)), 0.9)
    # --- el bombası: fırlatma (pim tıkı + savrulma), sekme (metal tık), patlama (büyük gümleme + çatırtı + döküntü)
    save("grenade_throw", mix(0.45, (0, click(5200, 0.03, 0.004, 0.7)), (0.05, filt(noise(0.35), 600, 4000) * np.sin(np.linspace(0, np.pi, n_(0.35))) ** 2 * 0.6)), 0.7)
    save("grenade_bounce", mix(0.25, (0, metal([1850, 2620, 4100], 0.2, 0.05, 0.8, 0.5))), 0.6)
    boom2 = mix(2.0, (0, sweep(70, 28, 1.6) * env(1.6, 0.003, 0.5) * 1.4), (0, filt(noise(1.5), hi=900) * env(1.5, 0.001, 0.35)),
                (0, filt(noise(0.3), 1500, 7000) * env(0.3, 0.0005, 0.05) * 0.9))
    crackle = np.zeros(n_(1.4))
    for _ in range(40):
        t = int(rng.uniform(0.05, 1.2) * SR)
        c = click(rng.uniform(1500, 5000), 0.02, 0.003, rng.uniform(0.1, 0.4))
        crackle[t:t + len(c)] += c[: len(crackle) - t]
    save("explosion", reverb(mix(2.2, (0, boom2), (0.05, crackle)), length=1.6, dec=0.5, wet=0.35), 0.95)
    # --- duvar kayması döngüsü: pürüzlü sürtünme (başı ve sonu örtüşür, dikişsiz döner)
    L = n_(1.0)
    raw = filt(noise(1.25), 300, 3200) * (0.6 + 0.4 * filt(noise(1.25), hi=8))
    loop = raw[:L].copy()
    k = n_(0.25)
    fade = np.linspace(0, 1, k)
    loop[:k] = loop[:k] * fade + raw[L:L + k] * (1 - fade)
    save("wall_slide", loop * 0.8, 0.5, fade=0.0001)
    # --- kürek: ağır savrulma (hava yarılır), çelik ağzın ete gömülmesi, duvara çarpıp çınlaması
    swing = filt(noise(0.4), 250, 1800) * np.sin(np.linspace(0, np.pi, n_(0.4))) ** 3 * 0.8
    save("shovel_swing", mix(0.45, (0, swing), (0.12, filt(noise(0.15), 1500, 5000) * env(0.15, 0.01, 0.05) * 0.25)), 0.75)
    chop = mix(0.5, (0, sweep(160, 50, 0.4) * env(0.4, 0.001, 0.07) * 1.2), (0, filt(noise(0.1), 300, 3000) * env(0.1, 0.0005, 0.02) * 1.3),
               (0.01, metal([620, 1480, 2330], 0.4, 0.09, 0.35, 0.2)))
    save("shovel_hit", reverb(chop, length=0.6, dec=0.25, wet=0.18), 0.95)
    save("shovel_clang", reverb(mix(0.8, (0, metal([900, 2140, 3370, 5200], 0.7, 0.18, 1.0, 0.6)), (0, click(4000, 0.03, 0.004, 0.8))), length=0.8, dec=0.3, wet=0.25), 0.7)
    # --- tekme boost: ayağın betona gömülmesi + hava yarılma (fırlatılma hissi)
    thump = sweep(120, 38, 0.35) * env(0.35, 0.001, 0.09) * 1.3
    whoosh = filt(noise(0.45), 400, 2600) * np.sin(np.linspace(0, np.pi, n_(0.45))) ** 2 * 0.55
    save("kick_boost", mix(0.5, (0, thump), (0, filt(noise(0.06), 200, 2500) * env(0.06, 0.0005, 0.015) * 1.1), (0.03, whoosh)), 0.9)
    # --- parry: parlak çelik çınlaması + ters hava yarılması (zamanın durduğu an)
    ping = metal([1320, 2970, 4410, 6230], 0.9, 0.25, 1.0, 0.5)
    rev = filt(noise(0.3), 800, 6000) * np.linspace(0, 1, n_(0.3)) ** 3 * 0.35
    save("parry", reverb(mix(1.0, (0, rev), (0.28, ping), (0.28, click(5000, 0.02, 0.003, 0.9))), length=1.0, dec=0.35, wet=0.3), 0.85)
    # --- hafif makineli (SMG): kısa, kuru çatlama + mekanizma tıkı (seri atışta üst üste biner)
    smg = shot(crack=0.95, body_dec=0.03, body_lp=5200, thump_f=150, thump_dec=0.04, tail=0.22, tail_dec=0.22, d=0.8)
    smg += mix(len(smg) / SR, (0.028, click(3600, 0.03, 0.004, 0.3)))
    save("fire_smg", smg)
    print("ok", len(list(OUT.glob("*.wav"))), "dosya")

if __name__ == "__main__":
    main()
