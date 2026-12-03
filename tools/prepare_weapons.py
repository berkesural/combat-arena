"""Silah paketlerini (Sketchfab glTF zip'leri, CC-BY 4.0) oyuna hazırlar: dokuları 1024 px'e küçültür.
Çıktı: assets/models/weapons/<id>/ (scene.gltf, scene.bin, textures/, license.txt)
Kullanım: python3 tools/prepare_weapons.py <zip'lerin olduğu klasör>
Gerekenler: pip install pillow
"""
import io, sys, zipfile
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "models" / "weapons"
# zip adında geçen parça -> silah kimliği
ZIPS = {"nazi_pistol": "luger", "steampunk_revolver": "revolver", "thompson_contender": "contender",
        "revolver_shotgun": "shotgun", "renaissance_rifle": "rifle", "crossbow_animated": "crossbow"}
TEX = 1024


def pack(zpath: Path, wid: str) -> None:
    dst = OUT / wid
    (dst / "textures").mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zpath) as z:
        for name in z.namelist():
            if name.endswith("/"):
                continue
            data = z.read(name)
            if name.startswith("textures/"):
                im = Image.open(io.BytesIO(data))
                im.thumbnail((TEX, TEX), Image.LANCZOS)
                im.save(dst / name, optimize=True)
            elif name in ("scene.gltf", "scene.bin", "license.txt"):
                (dst / name).write_bytes(data)
    print(wid, sum(f.stat().st_size for f in dst.rglob("*") if f.is_file()) // 1024, "KB")


if __name__ == "__main__":
    src = Path(sys.argv[1])
    for z in sorted(src.glob("*.zip")):
        for key, wid in ZIPS.items():
            if key in z.name:
                pack(z, wid)
