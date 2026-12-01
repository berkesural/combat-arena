"""Revolver paketini oyuna hazırlar: dokuları 1024 px'e küçültür. (Karakter: tools/bake_character.py)
Kullanım: python3 tools/prepare_models.py <stylized_revolver klasörü>
"""
import shutil, sys
from pathlib import Path
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "models"


def gltf_pack(src: Path, name: str) -> None:
    dst = OUT / name
    (dst / "textures").mkdir(parents=True, exist_ok=True)
    for f in ("scene.gltf", "scene.bin", "license.txt"):
        shutil.copy(src / f, dst / f)
    for png in (src / "textures").glob("*.png"):
        im = Image.open(png)
        im.thumbnail((1024, 1024), Image.LANCZOS)
        im.save(dst / "textures" / png.name, optimize=True)


if __name__ == "__main__":
    gltf_pack(Path(sys.argv[1]), "revolver")
