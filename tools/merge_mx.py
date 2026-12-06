"""Blender'da gladyatör iskeletine bağlanmış Mixamo animasyonlarını (mx_anims.glb) gladiator.gltf'e ekler.

Akış (Blender tarafı, kullanıcının bilgisayarında MCP ile yapıldı):
  1) gladiator.gltf + "X Bot@*.fbx" (Mixamo) içe aktarılır.
  2) Dünya uzayında aktarım: hedef kemik yönleri kaynağın dinlenme yönüne hizalanır, her karede
     hedef_dünya = kaynak_dünya * ters(kaynak_dinlenme) * hedef_hizalı. Kalça konumu boy oranıyla,
     yatay ilerleme (ve tırmanmalarda dikey ilerleme) doğrusal olarak çıkarılır: animasyon yerinde oynar.
  3) "_Loop" kliplerinin son %18'i ilk kareye yumuşakça bağlanır (döngüde sıçrama yok).
  4) Sadece iskelet + MX_* aksiyonları mx_anims.glb olarak dışa aktarılır (30 kare/sn).
Bu betik: mx_anims.glb'deki klipleri kemik adlarıyla eşleyip gladiator.gltf'in anims.bin'ine ekler
(aynı adlı eski klip varsa değiştirir). Sonra tools/bake_warrior.py ile üçüncü şahıs karaktere aktarılır.

Kullanım: python3 tools/merge_mx.py tools/src/mx_anims.glb
"""
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GLTF = ROOT / "assets" / "models" / "gladiator" / "gladiator.gltf"


def read_glb(path):
    d = Path(path).read_bytes()
    jl = struct.unpack("<I", d[12:16])[0]
    g = json.loads(d[20:20 + jl])
    off = 20 + jl
    bl = struct.unpack("<I", d[off:off + 4])[0]
    return g, d[off + 8:off + 8 + bl]


def main(glb):
    mg, mbin = read_glb(glb)
    g = json.loads(GLTF.read_text())
    abin_path = GLTF.parent / g["buffers"][1]["uri"]
    abin = bytearray(abin_path.read_bytes())
    gnode = {n.get("name"): i for i, n in enumerate(g["nodes"])}
    names = {a["name"] for a in mg["animations"]}
    g["animations"] = [a for a in g["animations"] if a["name"] not in names]

    def copy_accessor(i):
        a = mg["accessors"][i]
        bv = mg["bufferViews"][a["bufferView"]]
        comp = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        assert a["componentType"] == 5126, "yalnız float32"
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = mbin[start:start + a["count"] * comp * 4]
        while len(abin) % 4:
            abin.append(0)
        g["bufferViews"].append({"buffer": 1, "byteOffset": len(abin), "byteLength": len(raw)})
        abin.extend(raw)
        na = {"bufferView": len(g["bufferViews"]) - 1, "componentType": 5126, "count": a["count"], "type": a["type"]}
        if "min" in a:
            na["min"], na["max"] = a["min"], a["max"]
        g["accessors"].append(na)
        return len(g["accessors"]) - 1

    for a in mg["animations"]:
        samplers, channels = [], []
        for ch in a["channels"]:
            node = mg["nodes"][ch["target"]["node"]].get("name")
            if node not in gnode:
                continue
            s = a["samplers"][ch["sampler"]]
            samplers.append({"input": copy_accessor(s["input"]), "output": copy_accessor(s["output"]),
                             "interpolation": s.get("interpolation", "LINEAR")})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": gnode[node], "path": ch["target"]["path"]}})
        g["animations"].append({"name": a["name"], "samplers": samplers, "channels": channels})
    g["buffers"][1]["byteLength"] = len(abin)
    abin_path.write_bytes(bytes(abin))
    GLTF.write_text(json.dumps(g))
    print("eklendi:", sorted(names), "toplam klip", len(g["animations"]), "anims.bin", len(abin) // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1])
