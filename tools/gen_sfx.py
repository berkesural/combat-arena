"""Geçici sesler (sentez): python3 tools/gen_sfx.py -> assets/audio/*.wav (44.1 kHz mono)."""
import wave
import numpy as np

SR = 44100
rng = np.random.default_rng(3)
OUT = "assets/audio/"


def env(n, attack, decay):
    t = np.arange(n) / SR
    return np.minimum(1.0, t / max(attack, 1e-4)) * np.exp(-t / decay)


def lowpass(x, a):
    y = np.zeros_like(x)
    for i in range(1, len(x)):
        y[i] = y[i - 1] + a * (x[i] - y[i - 1])
    return y


def tone(f0, f1, dur):
    n = int(SR * dur)
    f = np.linspace(f0, f1, n)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def save(name, x, gain=0.9):
    x = x / (np.abs(x).max() + 1e-9) * gain
    with wave.open(OUT + name + ".wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def noise(dur):
    return rng.uniform(-1, 1, int(SR * dur))


d = 0.35
save("pistol", lowpass(noise(d), 0.5) * env(int(SR * d), 0.001, 0.05) + tone(140, 45, d) * env(int(SR * d), 0.001, 0.08) * 1.2)
d = 0.25
save("punch", tone(110, 40, d) * env(int(SR * d), 0.002, 0.05) + lowpass(noise(d), 0.15) * env(int(SR * d), 0.001, 0.03))
d = 0.12
save("step", lowpass(noise(d), 0.08) * env(int(SR * d), 0.002, 0.025), 0.5)
d = 0.35
n = noise(d)
save("dash", lowpass(n, 0.06) * np.sin(np.linspace(0, np.pi, len(n))) ** 2, 0.7)
d = 0.5
save("slide", lowpass(noise(d), 0.12) * np.sin(np.linspace(0, np.pi, int(SR * d))), 0.5)
d = 0.3
save("land", tone(90, 35, d) * env(int(SR * d), 0.002, 0.06) + lowpass(noise(d), 0.1) * env(int(SR * d), 0.001, 0.04))
d = 0.08
save("hit", tone(1800, 1400, d) * env(int(SR * d), 0.001, 0.02), 0.5)
d = 0.35
save("headshot", (tone(1300, 1300, d) + tone(2600, 2600, d) * 0.4) * env(int(SR * d), 0.001, 0.1), 0.6)
d = 0.6
c = np.zeros(int(SR * d))
for t0, f in ((0.0, 900), (0.35, 1300)):
    i = int(SR * t0)
    k = tone(f, f * 0.7, 0.05) * env(int(SR * 0.05), 0.0005, 0.01)
    c[i:i + len(k)] += k
save("reload", c, 0.5)
print("ok")

# isabet işareti tıkı: çok kısa, parlak, kulağı yormayan "tık"
d = 0.045
save("hitmark", (tone(3200, 2600, d) + tone(1600, 1300, d) * 0.5) * env(int(SR * d), 0.0005, 0.008), 0.45)

# kanca: metalik "çat" + ip vınlaması
d = 0.22
save("hook", tone(700, 300, d) * env(int(SR * d), 0.001, 0.03) * 0.8 + lowpass(noise(d), 0.25) * env(int(SR * d), 0.001, 0.07) * 0.6, 0.6)
