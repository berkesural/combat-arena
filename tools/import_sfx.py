"""Kullanıcının verdiği hazır ses paketlerinden seçilenleri oyuna alır (tek kanal, 16 bit, 44.1 kHz).

Kaynaklar (repoda değil, kullanıcının "godot game" klasöründe):
  a = free-retro-fps-sounds-audio.zip (ticari kullanım serbest, atıf gerekmez)
  b = "Weapon SFX 20 sounds.zip"
Her ses: başındaki sessizlik kırpılır, en fazla `dur` saniye alınır, sonu yumuşak kapanır, tepe -1 dBFS.
Buradaki adlar gen_sfx.py / gen_weapon_sfx.py tarafından üretilmez (IMPORTED listesiyle atlanır).

Kullanım: python3 tools/import_sfx.py <a klasörü> <b klasörü>
Gerekenler: ffmpeg, numpy
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
SR = 44100
# oyun adı: (paket, dosya, en uzun süre sn, kazanç)
PICKS = {
    "fire_luger": ("a", "pistol-shot-1.wav", 0.8, 0.9),
    "fire_smg": ("b", "GUN 24bit.wav", 0.6, 0.85),
    "fire_shotgun": ("b", "HEAVY GUN 3 24bit.wav", 1.4, 0.95),
    "fire_rifle": ("b", "HEAVY GUN 24bit.wav", 2.2, 0.95),
    "explosion": ("b", "EXPLOSION 24bit.wav", 3.2, 0.95),
    "impact": ("a", "bullet-hit-wall-1.wav", 0.5, 0.7),
    "dry": ("a", "ammo-empty-click.wav", 0.35, 0.7),
    "step": ("a", "footstep-metal-grate.wav", 0.4, 0.6),
    "punch": ("b", "PUNCH 2 24bit.wav", 0.47, 0.9),
    "shovel_swing": ("b", "LIGHT SWORD 24bit.wav", 0.4, 0.75),
    "shovel_hit": ("b", "MACE 24bit.wav", 0.7, 0.95),
    "shovel_clang": ("b", "HAMMER 24bit.wav", 0.47, 0.8),
    "bot_pain": ("a", "zombie-soldier-pain.wav", 0.6, 0.8),
    "ui_move": ("a", "menu-move.wav", 0.3, 0.5),
}
IMPORTED = set(PICKS)
# Çıkan silahların sesleri (revolver, contender, tatar yayı, kırma tüfek, rüzgâr): üreteçler artık yazmaz
RETIRED = {"break_close", "break_open", "cyl_close", "cyl_open", "fire_contender", "fire_crossbow",
           "fire_revolver", "ram", "shell_eject", "shells_drop", "wind"}


def load(path: Path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.int16).astype(float) / 32768.0


def shape(x: np.ndarray, dur: float, gain: float) -> np.ndarray:
    peak = np.abs(x).max() + 1e-9
    start = int(np.argmax(np.abs(x) > peak * 0.02))
    x = x[max(0, start - int(0.002 * SR)):]
    x = x[: int(dur * SR)].copy()
    k = min(len(x) // 4, int(0.08 * SR))
    x[-k:] *= np.linspace(1, 0, k) ** 2
    return x / (np.abs(x).max() + 1e-9) * gain * 0.891          # -1 dBFS tavan


def save(name: str, x: np.ndarray) -> None:
    with wave.open(str(OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())


def main(a: str, b: str) -> None:
    roots = {"a": Path(a), "b": Path(b)}
    for name, (pack, fname, dur, gain) in PICKS.items():
        save(name, shape(load(roots[pack] / fname), dur, gain))
    print("ok", len(PICKS), "ses")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
