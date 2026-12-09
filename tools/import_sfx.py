"""Kullanıcının verdiği hazır ses paketlerinden seçilenleri oyuna alır (tek kanal, 16 bit, 44.1 kHz).

Kaynaklar (repoda değil, kullanıcının "godot game" klasöründe):
  a = free-retro-fps-sounds-audio.zip (ticari kullanım serbest, atıf gerekmez)
  b = "Weapon SFX 20 sounds.zip"
  c = audio.zip içindeki audio/ogg klasörü (silah atışı, şarjör, mekanizma, kovan sesleri; çeşitlemeli)
  d = Kenney paketlerinin açıldığı klasör (kenney_impact-sounds, kenney_interface-sounds; CC0)
Her ses: başındaki sessizlik kırpılır, en fazla `dur` saniye alınır, sonu yumuşak kapanır, tepe -1 dBFS.
Buradaki adlar gen_sfx.py / gen_weapon_sfx.py tarafından üretilmez (IMPORTED listesiyle atlanır).

Çeşitlemeli sesler ad_v1.wav, ad_v2.wav ... olarak yazılır; oyun her çalışta rastgele birini seçer (Sfx.stream).
Kullanım: python3 tools/import_sfx.py <a klasörü> <b klasörü> <c klasörü> <d klasörü>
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
    "fire_shotgun": ("b", "HEAVY GUN 3 24bit.wav", 1.4, 0.95),
    "explosion": ("b", "EXPLOSION 24bit.wav", 3.2, 0.95),
    "impact": ("a", "bullet-hit-wall-1.wav", 0.5, 0.7),
    "shovel_swing": ("b", "LIGHT SWORD 24bit.wav", 0.4, 0.75),
    "shovel_hit": ("b", "MACE 24bit.wav", 0.7, 0.95),
    "shovel_clang": ("b", "HAMMER 24bit.wav", 0.47, 0.8),
    "bot_pain": ("a", "zombie-soldier-pain.wav", 0.6, 0.8),
    "ui_move": ("a", "menu-move.wav", 0.3, 0.5),
}
# çeşitlemeli: oyun adı -> ([(dosya, katman dosyası ya da None)], en uzun süre, kazanç, katman kazancı)
# atışlar yakın atış + dış ortam kuyruğu katmanıyla dolgunlaştırılır
def _n(fmt: str, idx) -> list:
    return [fmt % i for i in idx]
VARIANTS = {
    "fire_luger": (list(zip(_n("Glock/glock_fire_cl_%02d.ogg", range(1, 7)), _n("9mm/9mm_Ext_Close-%03d.ogg", range(1, 7)))), 0.9, 0.9, 0.35),
    "fire_smg": (list(zip(_n("Mp5/MP5-%d.ogg", range(1, 5)), _n("9mm/9mm_Ext_Close-%03d.ogg", range(5, 9)))), 0.7, 0.85, 0.3),
    "fire_rifle": (list(zip(_n("m14/m14_fire_%02d.ogg", range(1, 7)), _n("762/762_Ext_Close-%03d.ogg", range(1, 7)))), 1.6, 0.95, 0.5),
    "dry": ([(f, None) for f in ["Glock/glock_fire_dry_01.ogg", "Glock/glock_fire_dry_02.ogg", "m14/m14_dryfire_01.ogg"]], 0.35, 0.7, 0),
    "p_mag_out": ([(f, None) for f in _n("357/357_mag_out_%02d.ogg", range(1, 4))], 0.5, 0.8, 0),
    "p_mag_in": ([(f, None) for f in _n("357/357_mag_in_%02d.ogg", range(1, 4))], 0.6, 0.85, 0),
    "p_slide": ([(f, None) for f in _n("357/357_action_down_%02d.ogg", range(1, 4))], 0.4, 0.85, 0),
    "smg_mag_out": ([(f, None) for f in _n("ak102/ak102_mag_out_%02d.ogg", range(1, 4))], 0.6, 0.8, 0),
    "smg_mag_in": ([(f, None) for f in _n("ak102/ak102_mag_in_%02d.ogg", range(1, 4))], 0.6, 0.85, 0),
    "smg_cock": ([(f, None) for f in _n("ak102/ak102_charge_hndl_%02d.ogg", range(1, 4))], 0.6, 0.85, 0),
    "rf_mag_out": ([(f, None) for f in _n("m14/m14_mag_out_%02d.ogg", range(1, 3))], 0.7, 0.8, 0),
    "rf_mag_in": ([(f, None) for f in _n("m14/m14_mag_in_%02d.ogg", range(1, 3))], 0.7, 0.85, 0),
    "rf_charge": ([(f, None) for f in _n("m14/m14_charge_hdl_%02d.ogg", range(1, 4))], 0.7, 0.85, 0),
    "grab": ([(f, None) for f in _n("fal/fal_foley_grab_%02d.ogg", range(1, 9))], 0.5, 0.6, 0),
    "casing_9mm": ([(f, None) for f in _n("9mm/9mmConcrete_shell_drop%02d.ogg", range(1, 6))], 0.8, 0.5, 0),
    "casing_762": ([(f, None) for f in _n("762/762Concrete_shell_drop%02d.ogg", range(1, 6))], 0.9, 0.5, 0),
}
# Kenney (d): oyun adı -> (dosya kalıbı, en fazla kaç çeşit, en uzun süre, kazanç)
KENNEY = {
    "step": ("kenney_impact-sounds/Audio/footstep_concrete_*.ogg", 5, 0.4, 0.55),
    "punch": ("kenney_impact-sounds/Audio/impactPunch_heavy_*.ogg", 5, 0.5, 0.9),
    "ui_hover": ("kenney_interface-sounds/Audio/tick_*.ogg", 3, 0.15, 0.45),
    "ui_click": ("kenney_interface-sounds/Audio/click_*.ogg", 5, 0.25, 0.6),
    "ui_toggle": ("kenney_interface-sounds/Audio/toggle_*.ogg", 4, 0.3, 0.6),
    "ui_tick": ("kenney_interface-sounds/Audio/scroll_*.ogg", 5, 0.15, 0.4),
    "ui_back": ("kenney_interface-sounds/Audio/back_*.ogg", 4, 0.4, 0.6),
    "ui_open": ("kenney_interface-sounds/Audio/open_*.ogg", 4, 0.5, 0.6),
    "ui_close": ("kenney_interface-sounds/Audio/close_*.ogg", 4, 0.5, 0.6),
}
IMPORTED = set(PICKS) | set(VARIANTS) | set(KENNEY)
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


def layered(c: Path, main_f: str, layer_f, layer_gain: float) -> np.ndarray:
    x = load(c / main_f)
    x = x / (np.abs(x).max() + 1e-9)
    if layer_f:
        y = load(c / layer_f)
        y = y / (np.abs(y).max() + 1e-9) * layer_gain
        n = max(len(x), len(y))
        x = np.pad(x, (0, n - len(x))) + np.pad(y, (0, n - len(y)))
    return x


def main(a: str, b: str, c: str, d: str) -> None:
    roots = {"a": Path(a), "b": Path(b)}
    for name, (pack, fname, dur, gain) in PICKS.items():
        save(name, shape(load(roots[pack] / fname), dur, gain))
    n = 0
    for name, (files, dur, gain, lg) in VARIANTS.items():
        old = OUT / (name + ".wav")
        if old.exists():
            old.unlink()                  # tek dosya yerine çeşitlemeler
        for i, (f, layer) in enumerate(files, 1):
            save("%s_v%d" % (name, i), shape(layered(Path(c), f, layer, lg), dur, gain))
            n += 1
    for name, (pattern, count, dur, gain) in KENNEY.items():
        old = OUT / (name + ".wav")
        if old.exists():
            old.unlink()
        for i, f in enumerate(sorted(Path(d).glob(pattern))[:count], 1):
            save("%s_v%d" % (name, i), shape(load(f), dur, gain))
            n += 1
    print("ok", len(PICKS), "ses +", n, "çeşitleme")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4])
