"""Yakın dövüş kürekini (Sketchfab "Omoplate De Sapeur", CC-BY 4.0) oyuna hazırlar.
Kullanım: python3 tools/prepare_melee.py <omoplate_de_sapeur_sapper_shovel.zip>
Çıktı: assets/models/melee/shovel/ (scene.gltf, scene.bin, 1024 px dokular, license.txt)
Ayrıca modelin "düzeltme" dönüşümünü yazdırır (viewmodel.gd SHOVEL_FIX): sap ucu orijinde, sap +Y boyunca,
kürek yüzü +Z'ye bakar, toplam boy LENGTH metre.
"""
import io, sys, zipfile
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from vm_preview import Gltf  # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "assets" / "models" / "melee" / "shovel"
TEX = 1024
LENGTH = 0.68          # gerçek bir istihkâm küreği ~ 0.6-0.7 m


def pack(zpath: Path) -> None:
    (OUT / "textures").mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zpath) as z:
        for name in z.namelist():
            if name.endswith("/"):
                continue
            data = z.read(name)
            if name.startswith("textures/"):
                im = Image.open(io.BytesIO(data))
                im.thumbnail((TEX, TEX), Image.LANCZOS)
                im.save(OUT / name, optimize=True)
            elif name in ("scene.gltf", "scene.bin", "license.txt"):
                (OUT / name).write_bytes(data)


def fix() -> None:
    g = Gltf(OUT / "scene.gltf")
    parts = g.meshes(g.worlds({}))
    v = np.concatenate([p[0] for p in parts])
    c = v.mean(0)
    _, _, vt = np.linalg.svd(v - c, full_matrices=False)
    axis = vt[0]
    t = (v - c) @ axis
    lo, hi = t.min(), t.max()
    # kürek ağzı geniş uçtadır: iki uçtaki kesit genişliğini karşılaştır
    def width(mask):
        w = v[mask] - c
        w = w - np.outer(w @ axis, axis)
        return np.linalg.norm(w, axis=1).max()
    end_lo = width(t < lo + (hi - lo) * 0.15)
    end_hi = width(t > hi - (hi - lo) * 0.15)
    if end_lo > end_hi:            # ağız düşük uçtaysa ekseni çevir: sap ucu -> ağız = +Y
        axis, t, lo, hi = -axis, -t, -hi, -lo
    handle = c + axis * lo
    blade = v[t > hi - (hi - lo) * 0.35] - c
    blade = blade - np.outer(blade @ axis, axis)
    _, _, bt = np.linalg.svd(blade - blade.mean(0), full_matrices=False)
    z = bt[2] - axis * (bt[2] @ axis)      # ağzın en ince yönü = yüz normali
    z /= np.linalg.norm(z)
    x = np.cross(axis, z)
    R = np.stack([x, axis, z])             # satırlar: model -> kanonik
    s = LENGTH / (hi - lo)
    B = R * s
    o = -B @ handle
    cols = [B[:, i] for i in range(3)]
    fmt = lambda a: "Vector3(%.6f, %.6f, %.6f)" % tuple(a)
    print("const SHOVEL_FIX := Transform3D(Basis(%s, %s, %s), %s)" % (fmt(cols[0]), fmt(cols[1]), fmt(cols[2]), fmt(o)))


if __name__ == "__main__":
    pack(Path(sys.argv[1]))
    fix()
    print("ok", sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file()) // 1024, "KB")
