"""Kullanıcının verdiği model paketlerini oyuna hazırlar: dokuları 1024 px'e küçültür, gerekenleri kopyalar.
Kullanım: python3 tools/prepare_models.py <fp_arms klasörü> <stylized_revolver klasörü> <AnimationLibrary_Godot_Standard.glb>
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
    gltf_pack(Path(sys.argv[1]), "fp_arms")
    gltf_pack(Path(sys.argv[2]), "revolver")
    (OUT / "mannequin").mkdir(parents=True, exist_ok=True)
    shutil.copy(sys.argv[3], OUT / "mannequin" / "mannequin.glb")
