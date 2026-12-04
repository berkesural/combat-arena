"""glTF küçültücü: kullanılmayan morph hedeflerini ve ikinci UV'yi atar, kullanılmayan veriyi buffer'dan temizler,
dokuları istenen boyuta indirir. Oyunda görünmeyen veri gider; şekil, iskelet ve animasyonlar aynı kalır.
Kullanım: python3 tools/slim_gltf.py <dosya.gltf> [doku_boyu]
Gerekenler: pip install pillow
"""
import json, sys
from pathlib import Path
from PIL import Image


def main(path: Path, tex: int) -> None:
    g = json.loads(path.read_text())
    bins = [(path.parent / b["uri"]).read_bytes() for b in g["buffers"]]
    for m in g["meshes"]:
        m.pop("weights", None)
        m.get("extras", {}).pop("targetNames", None)
        for p in m["primitives"]:
            p.pop("targets", None)
            p["attributes"].pop("TEXCOORD_1", None)
            p["attributes"].pop("COLOR_0", None)
    # kullanılan erişimciler
    used = set()
    for m in g["meshes"]:
        for p in m["primitives"]:
            used.update(p["attributes"].values())
            if "indices" in p:
                used.add(p["indices"])
    for s in g.get("skins", []):
        if "inverseBindMatrices" in s:
            used.add(s["inverseBindMatrices"])
    for a in g.get("animations", []):
        for sm in a["samplers"]:
            used.update((sm["input"], sm["output"]))
    amap = {old: new for new, old in enumerate(sorted(used))}
    g["accessors"] = [g["accessors"][i] for i in sorted(used)]
    for m in g["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: amap[v] for k, v in p["attributes"].items()}
            if "indices" in p:
                p["indices"] = amap[p["indices"]]
    for s in g.get("skins", []):
        if "inverseBindMatrices" in s:
            s["inverseBindMatrices"] = amap[s["inverseBindMatrices"]]
    for a in g.get("animations", []):
        for sm in a["samplers"]:
            sm["input"], sm["output"] = amap[sm["input"]], amap[sm["output"]]
    # kullanılan bufferView'lar, her buffer yeniden paketlenir
    vused = sorted({a["bufferView"] for a in g["accessors"] if "bufferView" in a})
    vmap = {old: new for new, old in enumerate(vused)}
    packed = [bytearray() for _ in bins]
    views = []
    for i in vused:
        bv = g["bufferViews"][i]
        out = packed[bv["buffer"]]
        while len(out) % 4:
            out.append(0)
        o = bv.get("byteOffset", 0)
        data = bins[bv["buffer"]][o:o + bv["byteLength"]]
        bv["byteOffset"] = len(out)
        out.extend(data)
        views.append(bv)
    g["bufferViews"] = views
    for a in g["accessors"]:
        if "bufferView" in a:
            a["bufferView"] = vmap[a["bufferView"]]
    for b, data in zip(g["buffers"], packed):
        b["byteLength"] = len(data)
        (path.parent / b["uri"]).write_bytes(bytes(data))
    for img in g.get("images", []):
        if "uri" in img:
            f = path.parent / img["uri"]
            im = Image.open(f)
            if max(im.size) > tex:
                im.thumbnail((tex, tex), Image.LANCZOS)
                im.save(f, optimize=True)
    path.write_text(json.dumps(g))
    print(path.name, "buffer:", [len(p) // 1024 for p in packed], "KB")


if __name__ == "__main__":
    main(Path(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 1024)
