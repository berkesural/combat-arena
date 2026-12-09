"""itch.io'dan indirilen CC0 PS1 doku paketlerinden seçilenleri oyuna alır (128 px, olduğu gibi).

Kaynak klasörde (repoda değil) zip'lerin açılmış halleri beklenir:
  SBS_-_Tiny_Texture_Pack_3_-_Small  (Screaming Brain Studios, CC0)
  lo-fi_textures_v2.5                (thatguynm, CC0)
Kullanım: python3 tools/import_itch_textures.py <kaynak klasör>
Gerekenler: Pillow
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "textures" / "retro"
PICKS = {
    "plate": "lo-fi_textures_v2.5/128px/metal1.png",                                   # yürüme yolu: paslı baklava sac
    "rust": "SBS_-_Tiny_Texture_Pack_3_-_Small/128x128/Metal/Metal_13-128x128.png",   # paslı boyalı demir
    "steel": "SBS_-_Tiny_Texture_Pack_3_-_Small/128x128/Metal/Metal_19-128x128.png",  # boru ve korkuluk
}


def main(src: str) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, f in PICKS.items():
        Image.open(Path(src) / f).convert("RGB").save(OUT / (name + ".png"), optimize=True)
    print("ok", len(PICKS), "doku ->", OUT)


if __name__ == "__main__":
    main(sys.argv[1])
