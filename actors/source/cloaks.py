"""Bake alternate cloth palettes onto EDILAS's original hero animation sheets."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
BASE = "231b38 352746 4f3b66 73527b 9e7184 551e40 9e2842 d84137 fa7136 ffc85b"
DYES = {
    1: "102a36 193e4a 27636d 468b90 7dbab3 542b28 874631 ba6b3c eb9a52 ffd387",
    2: "192c26 2a4434 476844 719155 afbc74 463a39 756056 a58b79 d6bfa2 f4e5c4",
    3: "20213b 303559 434e80 6672a6 97a3d4 442342 74426f ab6797 da98bf f9cada",
}
out = ROOT / "actors" / "cloaks"
out.mkdir(exist_ok=True)
for sheet in ["pilgrim", "blades", "tools", "relics", "spar_hero"]:
    original = ROOT / ("arena" if sheet == "spar_hero" else "actors") / (sheet + ".png")
    source = Image.open(original).convert("RGBA")
    indexed = source.convert("RGB").convert("P", palette=Image.Palette.ADAPTIVE, colors=256, dither=Image.Dither.NONE)
    assert indexed.convert("RGB").tobytes() == source.convert("RGB").tobytes()
    rgb = indexed.getpalette("RGB")
    for dye, ramp in DYES.items():
        palette = rgb.copy()
        mapping = dict(zip(BASE.split(), ramp.split()))
        for index in range(0, len(rgb), 3):
            replacement = mapping.get(bytes(rgb[index:index+3]).hex())
            if replacement:
                palette[index:index+3] = bytes.fromhex(replacement)
        # Keep the original alpha channel byte-for-byte, including empty cells.
        recolored = indexed.copy()
        recolored.putpalette(palette)
        image = recolored.convert("RGB").convert("RGBA")
        image.putalpha(source.getchannel("A"))
        image.save(out / f"{sheet}_{dye}.png", optimize=True)
