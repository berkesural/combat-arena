"""VSSK Vykhlop (Sketchfab, Diamonddogkz, Sketchfab Standard lisansı) -> tüfeğin görünüş modeli.

PS1 görünümü için yalnız renk dokusu kalır (512 px), normal/metal-pürüz/gölge dokuları atılır;
saydam çıkartmalar kesik saydamlığa (MASK) çevrilir. Geometri olduğu gibi.
Kullanım: python3 tools/import_vssk.py <sketchfab glTF klasörü (scene.gltf, scene.bin, textures/)>
Gerekenler: pip install pillow
"""
import json, shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "models" / "rifle_vssk"
TEX = 512


def main(src: str) -> None:
    s = Path(src)
    g = json.loads((s / "scene.gltf").read_text())
    keep = set()
    for m in g["materials"]:
        for k in ("normalTexture", "occlusionTexture"):
            m.pop(k, None)
        pbr = m.setdefault("pbrMetallicRoughness", {})
        pbr.pop("metallicRoughnessTexture", None)
        pbr["metallicFactor"] = 0.35
        pbr["roughnessFactor"] = 0.7
        if m.get("alphaMode") == "BLEND" and m["name"] != "M_ScopeGlass":
            m["alphaMode"] = "MASK"          # çıkartma/etiketler: kesik saydamlık (sıralama derdi yok)
            m["alphaCutoff"] = 0.5
        if "baseColorTexture" in pbr:
            keep.add(g["textures"][pbr["baseColorTexture"]["index"]]["source"])
    # kullanılmayan görselleri at, kalanları yeniden numarala
    order = sorted(keep)
    remap_img = {o: i for i, o in enumerate(order)}
    tex_new, tex_map = [], {}
    for ti, t in enumerate(g["textures"]):
        if t["source"] in remap_img:
            tex_map[ti] = len(tex_new)
            tex_new.append({**t, "source": remap_img[t["source"]]})
    for m in g["materials"]:
        bc = m["pbrMetallicRoughness"].get("baseColorTexture")
        if bc:
            bc["index"] = tex_map[bc["index"]]
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*"):
        if old.suffix != ".import":
            old.unlink()
    imgs = []
    for o in order:
        uri = g["images"][o]["uri"]
        fn = Path(uri).name
        im = Image.open(s / uri)
        im = im.convert("RGBA" if "A" in im.getbands() and im.getchannel("A").getextrema()[0] < 250 else "RGB")
        im.thumbnail((TEX, TEX), Image.LANCZOS)
        if fn.startswith("M_Details"):
            # dipçikteki parlak mavi etiket ekranda "tablet" gibi duruyor: griye çek
            px = im.load()
            for y in range(im.size[1]):
                for x in range(im.size[0]):
                    c = px[x, y]
                    if c[2] > 110 and c[2] > c[0] + 50 and c[2] > c[1] + 30:
                        gr = (c[0] + c[1] + c[2]) // 3 // 2
                        px[x, y] = (gr, gr, gr) + tuple(c[3:])
        im.save(OUT / fn, optimize=True)
        imgs.append({"uri": fn})
    g["images"], g["textures"] = imgs, tex_new
    shutil.copy(s / "scene.bin", OUT / "scene.bin")
    (OUT / "scene.gltf").write_text(json.dumps(g))
    print("ok", len(imgs), "doku ->", OUT)


if __name__ == "__main__":
    main(sys.argv[1])
