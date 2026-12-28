#!/usr/bin/env python3
"""Generate 18 crisp 16x16 RGBA pixel-art item assets for OurCraft v1.

Uses Pillow only. Output directory: assets/textures/items/*.png
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
from PIL import Image

SIZE = 16


def render_grid(grid: list[str], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    assert len(grid) == SIZE, f"Expected {SIZE} rows, got {len(grid)}"
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(grid):
        assert len(row) == SIZE, f"Row {y} expected {SIZE} cols, got {len(row)}"
        for x, ch in enumerate(row):
            if ch != ".":
                px[x, y] = palette[ch]
    return img


PICKAXE_GRID = [
    "................",
    "......OOOOO.....",
    "....OOHHHHHO....",
    "...OHHMMMMHHO...",
    "..OHMDDDDMMHMO..",
    "..OMD....OOMMO..",
    "..OO......OGMO..",
    ".........OGGDO..",
    "........OGGDO...",
    ".......OGGDO....",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    "..OOOO..........",
]

AXE_GRID = [
    "................",
    ".......OOOOO....",
    "......OHHHHMO...",
    ".....OHMMMMMHO..",
    "....OHMMDDDDMMO.",
    "....OHMDDGOMMMO.",
    "....OMMDGGOMMO..",
    ".....OOGGDOOO...",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    ".OGGDO..........",
    ".OGDO...........",
    "..OO............",
]

CAPING_GRID = [
    "................",
    "................",
    ".......OO.......",
    "......OHHO......",
    ".....OHMMHO.....",
    "....OHMDDMHO....",
    "...OHMDDDDMHO...",
    "..OHMMDDHHMMHO..",
    ".OHMDDDDDDDDMHO.",
    "OHMMMMMMMMMMMMHO",
    "OODDDDDDDDDDDDOO",
    "....OR....RO....",
    ".....OR..RO.....",
    "......ORRO......",
    ".......OO.......",
    "................",
]

TOPI_VULKANIK_GRID = [
    "................",
    "................",
    ".....OOOOOO.....",
    "...OOHHHHHHOO...",
    "..OHHMMGGMMHHO..",
    ".OHMMDDDDDDMMHO.",
    ".OMDDGGGGGGDDMO.",
    ".OMDDDDDDDDDDMO.",
    ".OMDDDOOOODDDMO.",
    ".OMDDO....ODDMO.",
    ".OMDD......DDMO.",
    "..OO........OO..",
    "................",
    "................",
    "................",
    "................",
]

BAJU_TENUN_GRID = [
    "................",
    "....OOO..OOO....",
    "...OHHHOOHHHO...",
    "..OHMMHGGHMMHO..",
    ".OHMMMDDDDMMMHO.",
    ".OMMDDGGGGDDMMO.",
    ".OOMMDDDDDDMMOO.",
    "..OOMMGGGGMMOO..",
    "...OMMDDDDMMO...",
    "...OMMRRRRMMO...",
    "...OMMDDDDMMO...",
    "...OMMGGGGMMO...",
    "...OMDDDDDDMO...",
    "...OOOOOOOOOO...",
    "................",
    "................",
]

ZIRAH_VULKANIK_GRID = [
    "................",
    "...OOOO..OOOO...",
    "..OHHHHOOHHHHO..",
    ".OHMMMMGGMMMMHO.",
    ".OMMDDDDDDDDMMO.",
    ".OMMDGDDDDGDMMO.",
    ".OOMDDGGGGDDMOO.",
    "..OOMDDDDDDMOO..",
    "...OMMDGGDMMO...",
    "...OMMDDDDMMO...",
    "...OMMDGGDMMO...",
    "...OMDDDDDDMO...",
    "...OOHMMMMHOO...",
    "....OOOOOOOO....",
    "................",
    "................",
]

NASI_PANGGANG_GRID = [
    "................",
    ".....S....S.....",
    "......S....S....",
    ".....S....S.....",
    "................",
    "....OOOOOOOO....",
    "..OOGGLLLLGGOO..",
    ".OGLLWWCCWWLLGO.",
    "OGLLWWWWWWWWLLGO",
    "OGDWWCCWWCCWWDGO",
    "OGDDWWWWWWWWDDGO",
    ".OGGDDDDDDDDGGO.",
    "..OOGGGGGGGGOO..",
    "....OOOOOOOO....",
    "................",
    "................",
]

BAMBU_GRID = [
    "................",
    ".........OO.....",
    "....OO..OLLOO...",
    "...OHHO.OLGGO...",
    "...OGMO.OO......",
    "...ODDO....OO...",
    "...OHHO...OGHO..",
    "...OGMO...OGMO..",
    "...ODDO...ODDO..",
    ".OOOHHO...OHHO..",
    "OLLOGMO...OGMO..",
    ".OOODDO...ODDO..",
    "...OHHO...OHHO..",
    "...OGMO...OGMO..",
    "...OOOO...OOOO..",
    "................",
]

PADI_LIAR_GRID = [
    "................",
    "......OO..OO....",
    "....OOHHOOHHO...",
    "...OHGGOOHGGO...",
    "..OOGGDOOOGGDO..",
    "...OOGGDOOGGO...",
    "....OOGGOGGO....",
    ".....OGGDGO.....",
    "......OGGO......",
    ".....ORRRRO.....",
    ".....ORRRRO.....",
    ".....OGGGGO.....",
    "....OGGDDGGO....",
    "...OGGD..DGGO...",
    "...OOO....OOO...",
    "................",
]

BUAH_KELAPA_GRID = [
    "................",
    ".......OO.......",
    "......OGGO......",
    "....OOGGGGOO....",
    "...OGGLLLLGGO...",
    "..OGLLWWWWLLGO..",
    "..OGLWWCCWWLGO..",
    "..OGLWCCCCWLGO..",
    "..OGLLWWWWLLGO..",
    "..OGGDDDDDDGGO..",
    "...OGDDDDDDGO...",
    "...OBBDDDDBBO...",
    "....OBBBBBBO....",
    ".....OOOOOO.....",
    "................",
    "................",
]

OUTLINE = (24, 20, 18, 255)
HANDLE_WOOD = (146, 98, 54, 255)
HANDLE_DARK = (104, 68, 36, 255)
HANDLE_BAMBU = (132, 168, 72, 255)


def make_tool_palette(head_hi, head_mid, head_dark, grip=HANDLE_WOOD, grip_dark=HANDLE_DARK) -> dict[str, tuple[int, int, int, int]]:
    return {
        "O": OUTLINE,
        "H": (*head_hi, 255),
        "M": (*head_mid, 255),
        "D": (*head_dark, 255),
        "G": grip,
        "g": grip_dark,
    }


def build_all_sprites() -> dict[str, Image.Image]:
    sprites: dict[str, Image.Image] = {}

    tool_tiers = {
        "bambu": ((166, 206, 94), (126, 166, 68), (86, 118, 46), HANDLE_BAMBU),
        "batu": ((176, 172, 164), (132, 128, 122), (92, 88, 84), HANDLE_WOOD),
        "tembaga": ((236, 164, 102), (196, 114, 64), (136, 74, 42), HANDLE_WOOD),
        "besi": ((224, 232, 238), (168, 178, 188), (110, 118, 128), HANDLE_WOOD),
        "pusaka": ((255, 224, 102), (236, 166, 44), (164, 92, 24), (124, 72, 46, 255)),
    }
    for tier, (hi, mid, dark, grip) in tool_tiers.items():
        pal = make_tool_palette(hi, mid, dark, grip)
        sprites[f"beliung_{tier}.png"] = render_grid(PICKAXE_GRID, pal)
        sprites[f"kapak_{tier}.png"] = render_grid(AXE_GRID, pal)

    sprites["caping.png"] = render_grid(CAPING_GRID, {
        "O": OUTLINE,
        "H": (236, 212, 146, 255),
        "M": (204, 172, 104, 255),
        "D": (156, 124, 68, 255),
        "R": (188, 56, 48, 255),
    })

    sprites["topi_vulkanik.png"] = render_grid(TOPI_VULKANIK_GRID, {
        "O": OUTLINE,
        "H": (102, 92, 108, 255),
        "M": (64, 58, 72, 255),
        "D": (42, 36, 48, 255),
        "G": (246, 134, 38, 255),
    })

    sprites["baju_tenun.png"] = render_grid(BAJU_TENUN_GRID, {
        "O": OUTLINE,
        "H": (186, 82, 68, 255),
        "M": (146, 54, 48, 255),
        "D": (96, 38, 38, 255),
        "G": (232, 188, 78, 255),
        "R": (58, 92, 138, 255),
    })

    sprites["zirah_vulkanik.png"] = render_grid(ZIRAH_VULKANIK_GRID, {
        "O": OUTLINE,
        "H": (108, 98, 118, 255),
        "M": (66, 58, 76, 255),
        "D": (40, 34, 48, 255),
        "G": (252, 142, 36, 255),
    })

    sprites["nasi_panggang.png"] = render_grid(NASI_PANGGANG_GRID, {
        "O": OUTLINE,
        "G": (68, 126, 54, 255),
        "L": (98, 162, 74, 255),
        "D": (48, 92, 38, 255),
        "W": (242, 232, 206, 255),
        "C": (162, 102, 52, 255),
        "S": (240, 240, 232, 170),
    })

    sprites["bambu.png"] = render_grid(BAMBU_GRID, {
        "O": OUTLINE,
        "H": (162, 204, 88, 255),
        "G": (112, 164, 62, 255),
        "M": (88, 138, 48, 255),
        "D": (62, 102, 36, 255),
        "L": (132, 188, 74, 255),
    })

    sprites["padi_liar.png"] = render_grid(PADI_LIAR_GRID, {
        "O": OUTLINE,
        "H": (248, 218, 104, 255),
        "G": (218, 174, 64, 255),
        "D": (164, 124, 42, 255),
        "R": (168, 66, 46, 255),
    })

    sprites["buah_kelapa.png"] = render_grid(BUAH_KELAPA_GRID, {
        "O": OUTLINE,
        "G": (76, 134, 54, 255),
        "L": (108, 166, 72, 255),
        "D": (56, 98, 42, 255),
        "B": (118, 76, 44, 255),
        "W": (242, 238, 224, 255),
        "C": (182, 216, 228, 255),
    })

    return sprites


def verify_all(items_dir: Path, expected_names: list[str]) -> None:
    for name in expected_names:
        p = items_dir / name
        assert p.exists(), f"Missing item asset: {p}"
        img = Image.open(p)
        assert img.size == (SIZE, SIZE), f"{name} expected {SIZE}x{SIZE}, got {img.size}"
        assert img.mode == "RGBA", f"{name} expected RGBA, got {img.mode}"
        px = img.load()
        opaque = 0
        colors = set()
        for y in range(SIZE):
            for x in range(SIZE):
                r, g, b, a = px[x, y]
                if a >= 128:
                    opaque += 1
                    colors.add((r, g, b))
        assert 24 <= opaque <= 220, f"{name} opaque pixel count {opaque} out of [24..220]"
        assert len(colors) >= 3, f"{name} needs >= 3 distinct colors, got {len(colors)}"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-check", action="store_true")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    items_dir = repo_root / "assets" / "textures" / "items"
    items_dir.mkdir(parents=True, exist_ok=True)

    sprites = build_all_sprites()
    for name, img in sprites.items():
        out_path = items_dir / name
        tmp_path = out_path.with_suffix(".png.tmp")
        img.save(tmp_path, format="PNG")
        os.replace(tmp_path, out_path)

    if args.self_check:
        verify_all(items_dir, list(sprites.keys()))
        print(f"OK: {len(sprites)} item pixel-art assets verified (16x16 RGBA)")
    else:
        print(f"Generated {len(sprites)} item PNGs in {items_dir}")


if __name__ == "__main__":
    main()
