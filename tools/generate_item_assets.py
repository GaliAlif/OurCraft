#!/usr/bin/env python3
"""Generate 53 crisp 16x16 RGBA pixel-art item assets for OurCraft v1.4.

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

PICKAXE_ROUGH_GRID = [
    "................",
    ".......OOOO.....",
    ".....OOHHHHO....",
    "...OOHHMMMMHO...",
    "..OHMDDDDMFFMO..",
    "..OMD...OFFFMO..",
    "..OO.....OFGFO..",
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

AXE_ROUGH_GRID = [
    "................",
    ".......OOOOO....",
    "......OHHHMMO...",
    ".....OHMMMMMHO..",
    "....OHMDDDFFMFO.",
    "....OMMDDGFFFMO.",
    "....OOMDDGGFFO..",
    ".....OOGFFOOO...",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    ".OGGDO..........",
    ".OGDO...........",
    "..OO............",
]

SHOVEL_GRID = [
    "................",
    "..........OOOO..",
    ".........OHHHHO.",
    "........OHHMMHMO",
    "........OHMMDDMO",
    "........OMMDDMOO",
    ".........OOGMOO.",
    "........OGGDO...",
    ".......OGGDO....",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    "..OGDO..........",
    "..OOO...........",
]

TONGKAT_GRID = [
    "................",
    "............OO..",
    "...........OHMO.",
    "..........OHMDO.",
    ".........OHMDO..",
    "........OHMDO...",
    ".......OHMDOO...",
    "......OHMDOMO...",
    ".....OHMDO.OO...",
    "....OHMDO.......",
    "...OHMDO........",
    "..OHMDO.........",
    ".OHMDO..........",
    ".OMDO...........",
    "..OO............",
    "................",
]

SERAT_ALAM_GRID = [
    "................",
    "................",
    "......OO..OO....",
    ".....OLOO.OLO...",
    "...OO.OLOOLLO...",
    "..OLLO.OLLLLOO..",
    "..OLLOOLLLLLDO..",
    "...OLLLGGLLDDO..",
    "...OGGGDDGGDO...",
    "....ODGDDGDO....",
    "...OLLGDDGGDO...",
    "..OLLOGDOOLLDO..",
    "..OOO..OO..OOO..",
    "................",
    "................",
    "................",
]

TALI_SERAT_GRID = [
    "................",
    "................",
    ".....OOOOOO.....",
    "...OOHLLLLHOO...",
    "..OHLDDDDDDMMO..",
    ".OHMDDOOOODDMMO.",
    ".OLMDO....ODMDO.",
    ".OLMDDOOOODLMDO.",
    ".OOMLLLLLLLLMO..",
    "..OOHLLLLDDMMO..",
    "...ODDDMMMMDDO..",
    "..OMMOOOOOODDMO.",
    "..OMMO.....OMMO.",
    "...OO.......OO..",
    "................",
    "................",
]

INGOT_GRID = [
    "................",
    "................",
    "................",
    "................",
    ".....OOOOOOO....",
    "....OHHHHHHHO...",
    "...OHHMMMMMMHO..",
    "..OHHMMMMMMMDMO.",
    ".OHHMMMMMMDDMMMO",
    ".OMMMDDDDDDMMMDO",
    ".OMMDDDDDDDDMDDO",
    "..OODDDDDDDDOO..",
    "....OOOOOOOO....",
    "................",
    "................",
    "................",
]

TABUNG_AIR_GRID = [
    "................",
    "................",
    "......OOOOOO....",
    ".....OCCCCCCOO..",
    "....OCDDDDDDCCO.",
    "....OLLMMMMMLLO.",
    "....OHLMMGGMLHO.",
    "....OTTTTTTTTTO.",
    "....OHLMMGGMLHO.",
    "....OHLMMGGMLHO.",
    "....OTTTTTTTTTO.",
    "....OHLMMMMMDHO.",
    "....ODDDDDDDDDO.",
    ".....OOOOOOOOO..",
    "................",
    "................",
]

TABUNG_AIR_ISI_GRID = [
    "................",
    ".........O......",
    "......OOOOOO....",
    ".....OOWWWWOO...",
    "....OWWBBBBWWOO.",
    "....OLLMMMMMLLO.",
    "....OHLMMGGMLHO.",
    "....OTTTTTTTTTO.",
    "....OHLMMBBMLHO.",
    "....OHLMMBBMLHO.",
    "....OTTTTTTTTTO.",
    "....OHLMMMMMDHO.",
    "....ODDDDDDDDDO.",
    ".....OOOOOOOOO..",
    "................",
    "................",
]

SPEAR_GRID = [
    ".............OO.",
    "............OHHO",
    "...........OHMHO",
    "..........OHMDMO",
    ".........OHMDOO.",
    ".........OMFDO..",
    "........OFGFO...",
    ".......OGGDO....",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    ".OGGDO..........",
    ".OGDO...........",
    "..OO............",
]

KERIS_GRID = [
    ".............OO.",
    "............OHHO",
    "...........OHMHO",
    "..........OHMDMO",
    "..........OMMDO.",
    ".........OHMDO..",
    "........OHMDMO..",
    "........OMMDO...",
    ".......OHMDO....",
    "......OHMDMO....",
    ".....OOOMDOO....",
    "....OGGGGGGO....",
    "....OOGWGOO.....",
    "...OOWWDO.......",
    "..OOWWDO........",
    "..OOOOO.........",
]

PERISAI_GRID = [
    "................",
    "....OOOOOOOO....",
    "..OOHHHHHHHHOO..",
    ".OHMMRRRRRRMMHO.",
    ".OMMDLLLLLLDMMO.",
    ".OMDLMMGGMMLDMO.",
    ".OMDLMGGGGMLDMO.",
    ".OMDLMMGGMMLDMO.",
    ".OMMDLLLLLLDMMO.",
    "..OMMDDDDDDMMO..",
    "..OMMRRRRRRMMO..",
    "...OMMDDDDMMO...",
    "....OMMDDMMO....",
    ".....OOMMOO.....",
    ".......OO.......",
    "................",
]

HOE_GRID = [
    "................",
    "......OOOOOO....",
    ".....OHHHHHMO...",
    "....OHMMDDDDMO..",
    "....OMD..OOGMO..",
    "....OO....OGMO..",
    ".........OGGDO..",
    "........OGGDO...",
    ".......OGGDO....",
    "......OGGDO.....",
    ".....OGGDO......",
    "....OGGDO.......",
    "...OGGDO........",
    "..OGGDO.........",
    "..OOOO..........",
    "................",
]

BIBIT_PADI_GRID = [
    "................",
    "................",
    "................",
    "......OO........",
    ".....OGGO..OO...",
    "....OHYYO.OGHO..",
    "....OYYDO.OYYO..",
    ".....OODO.OYDO..",
    "..OO..OO...OO...",
    ".OGHO.....OO....",
    ".OYYYO...OGGO...",
    ".OYYDO..OHYYO...",
    "..OOOD..OYYDO...",
    "...OO....OOO....",
    "................",
    "................",
]

BUCKET_EMPTY_GRID = [
    "................",
    ".....OOOOOO.....",
    "....OHMMMMHO....",
    "...OMDOOOODMO...",
    "...OMDDDDDDMO...",
    "..OOHMMMMMMHOO..",
    "..OHMMMMMMMMHO..",
    "..OMMMMMMMMMMO..",
    "...OMMMDDDDMO...",
    "...OMMMDDDDMO...",
    "...OMMMDDDDMO...",
    "....OMDDDDMO....",
    "....OMDDDDMO....",
    ".....OOOOOO.....",
    "................",
    "................",
]

BUCKET_FLUID_GRID = [
    "................",
    ".....OOOOOO.....",
    "....OHMMMMHO....",
    "...OMDWWWWLMO...",
    "...OMWLLLLWMO...",
    "..OOHMLLLLLMHOO.",
    "..OHMMMMMMMMHO..",
    "..OMMMLLMMMMMO..",
    "...OMLLLLDDMO...",
    "...OMMMDDDDMO...",
    "...OMMMDDDDMO...",
    "....OMDDDDMO....",
    "....OMDDDDMO....",
    ".....OOOOOO.....",
    "................",
    "................",
]

MEAT_GRID = [
    "................",
    "................",
    "........OOOO....",
    "......OOHHHHOO..",
    ".....OHHMMFFHHO.",
    "....OHMMFFMMMMHO",
    "...OHMMMMMMMDMHO",
    "..OHMFFMMMMDDMMO",
    "..OMMMMMMMDDDMO.",
    "..OMMMDDWWDDMMO.",
    "...OMDDWWWWDDMO.",
    "...OODDWWWWDOO..",
    ".....OOOWWOO....",
    "........OO......",
    "................",
    "................",
]

KULIT_HEWAN_GRID = [
    "................",
    "..OOO......OOO..",
    ".OHHHOOOOOOHHHO.",
    ".OHMMHHHHHHMMHO.",
    "..OHMMMMMMMMHO..",
    "...OMMLLLLMMO...",
    "...OMLLHHLLMO...",
    "...OMLLHHLLMO...",
    "...OMMLLLLMMO...",
    "..OHMMDDDDMMHO..",
    ".OHMMDDDDDDMMHO.",
    ".OMMDOOOOOODMMO.",
    ".OMDO......ODMO.",
    "..OO........OO..",
    "................",
    "................",
]

BULU_UNGGAS_GRID = [
    "................",
    "...........OOO..",
    ".........OOHHHO.",
    "........OHHWWHO.",
    ".......OHWWLLHO.",
    "......OHWWLLDO..",
    ".....OHWWLLDO...",
    "....OHWWLLDO....",
    "...OHWWLLDO.....",
    "...OQWLLDO......",
    "..OOQQLDO.......",
    "..OQQQOO........",
    "..OQQO..........",
    ".OQQO...........",
    ".OOO............",
    "................",
]

ESENSI_BARA_GRID = [
    "................",
    ".......OO.......",
    "......ORRO......",
    ".....ORFFRO.....",
    "....ORFFFFRO....",
    "...ORFFWWFFRO...",
    "..ORRFFWWFFRRO..",
    "..ORFFWWWWFFRO..",
    "..ORFFWWWWFFRO..",
    "..ORRFFWWFFRRO..",
    "...ODRRFFRRDO...",
    "....ODDRRDDO....",
    ".....OODDOO.....",
    ".......OO.......",
    "................",
    "................",
]

OUTLINE = (24, 20, 18, 255)
HANDLE_WOOD = (146, 98, 54, 255)
HANDLE_DARK = (104, 68, 36, 255)
HANDLE_BAMBU = (132, 168, 72, 255)


def make_tool_palette(head_hi, head_mid, head_dark, grip=HANDLE_WOOD) -> dict[str, tuple[int, int, int, int]]:
    return {
        "O": OUTLINE,
        "H": (*head_hi, 255),
        "M": (*head_mid, 255),
        "D": (*head_dark, 255),
        "G": grip,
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
        sprites[f"sekop_{tier}.png"] = render_grid(SHOVEL_GRID, pal)

    wood_pal = make_tool_palette((196, 152, 92), (164, 118, 68), (112, 76, 42), HANDLE_DARK)
    sprites["beliung_kayu.png"] = render_grid(PICKAXE_GRID, wood_pal)
    sprites["kapak_kayu.png"] = render_grid(AXE_GRID, wood_pal)
    sprites["sekop_kayu.png"] = render_grid(SHOVEL_GRID, wood_pal)

    rough_pal = make_tool_palette((164, 158, 148), (122, 116, 108), (82, 78, 74), HANDLE_WOOD)
    rough_pal["F"] = (192, 168, 104, 255)
    sprites["beliung_kasar.png"] = render_grid(PICKAXE_ROUGH_GRID, rough_pal)
    sprites["kapak_kasar.png"] = render_grid(AXE_ROUGH_GRID, rough_pal)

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
        "S": (240, 240, 232, 110),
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

    sprites["tongkat.png"] = render_grid(TONGKAT_GRID, {
        "O": OUTLINE,
        "H": (176, 128, 76, 255),
        "M": (138, 92, 50, 255),
        "D": (96, 62, 34, 255),
    })

    sprites["serat_alam.png"] = render_grid(SERAT_ALAM_GRID, {
        "O": OUTLINE,
        "L": (164, 184, 92, 255),
        "G": (118, 146, 68, 255),
        "D": (82, 102, 48, 255),
    })

    sprites["tali_serat.png"] = render_grid(TALI_SERAT_GRID, {
        "O": OUTLINE,
        "H": (218, 192, 122, 255),
        "L": (188, 158, 92, 255),
        "M": (146, 118, 66, 255),
        "D": (104, 82, 46, 255),
    })

    sprites["batangan_tembaga.png"] = render_grid(INGOT_GRID, {
        "O": OUTLINE,
        "H": (244, 178, 112, 255),
        "M": (202, 116, 62, 255),
        "D": (138, 72, 38, 255),
    })

    sprites["batangan_besi.png"] = render_grid(INGOT_GRID, {
        "O": OUTLINE,
        "H": (232, 238, 244, 255),
        "M": (172, 182, 192, 255),
        "D": (108, 118, 128, 255),
    })

    sprites["tabung_air.png"] = render_grid(TABUNG_AIR_GRID, {
        "O": OUTLINE,
        "C": (138, 168, 78, 255),
        "H": (162, 198, 92, 255),
        "L": (134, 174, 72, 255),
        "M": (104, 142, 54, 255),
        "G": (78, 112, 42, 255),
        "D": (48, 42, 34, 255),
        "T": (188, 158, 96, 255),
    })

    sprites["tabung_air_isi.png"] = render_grid(TABUNG_AIR_ISI_GRID, {
        "O": OUTLINE,
        "W": (142, 224, 244, 255),
        "B": (48, 164, 208, 255),
        "H": (162, 198, 92, 255),
        "L": (134, 174, 72, 255),
        "M": (104, 142, 54, 255),
        "G": (78, 112, 42, 255),
        "D": (58, 92, 38, 255),
        "T": (188, 158, 96, 255),
    })

    # v1.3 weapons & shield
    spear_wood_pal = make_tool_palette((206, 164, 102), (168, 122, 70), (114, 78, 42), HANDLE_DARK)
    spear_wood_pal["F"] = (196, 172, 108, 255)
    sprites["tombak_kayu.png"] = render_grid(SPEAR_GRID, spear_wood_pal)

    spear_stone_pal = make_tool_palette((184, 180, 172), (138, 134, 128), (94, 90, 86), HANDLE_WOOD)
    spear_stone_pal["F"] = (196, 172, 108, 255)
    sprites["tombak_batu.png"] = render_grid(SPEAR_GRID, spear_stone_pal)

    spear_iron_pal = make_tool_palette((232, 240, 246), (174, 184, 194), (112, 122, 132), HANDLE_DARK)
    spear_iron_pal["F"] = (198, 62, 48, 255)
    sprites["tombak_besi.png"] = render_grid(SPEAR_GRID, spear_iron_pal)

    sprites["keris_pusaka.png"] = render_grid(KERIS_GRID, {
        "O": OUTLINE,
        "H": (255, 226, 110, 255),
        "M": (232, 162, 48, 255),
        "D": (132, 72, 28, 255),
        "G": (244, 196, 68, 255),
        "W": (146, 86, 46, 255),
    })

    sprites["perisai_kayu.png"] = render_grid(PERISAI_GRID, {
        "O": OUTLINE,
        "H": (204, 158, 98, 255),
        "L": (176, 128, 74, 255),
        "M": (146, 98, 54, 255),
        "D": (96, 62, 34, 255),
        "R": (164, 172, 182, 255),
        "G": (228, 186, 76, 255),
    })

    # v1.3 meat & mob drops
    sprites["daging_mentah.png"] = render_grid(MEAT_GRID, {
        "O": OUTLINE,
        "H": (226, 96, 92, 255),
        "M": (184, 52, 54, 255),
        "D": (128, 32, 38, 255),
        "F": (244, 174, 168, 255),
        "W": (240, 234, 218, 255),
    })

    sprites["daging_panggang.png"] = render_grid(MEAT_GRID, {
        "O": OUTLINE,
        "H": (196, 118, 62, 255),
        "M": (148, 78, 38, 255),
        "D": (92, 46, 24, 255),
        "F": (228, 176, 98, 255),
        "W": (236, 224, 198, 255),
    })

    sprites["kulit_hewan.png"] = render_grid(KULIT_HEWAN_GRID, {
        "O": OUTLINE,
        "H": (188, 134, 82, 255),
        "L": (162, 108, 62, 255),
        "M": (136, 86, 48, 255),
        "D": (94, 58, 32, 255),
    })

    sprites["bulu_unggas.png"] = render_grid(BULU_UNGGAS_GRID, {
        "O": OUTLINE,
        "H": (246, 242, 232, 255),
        "W": (228, 218, 196, 255),
        "L": (192, 174, 144, 255),
        "D": (146, 126, 98, 255),
        "Q": (214, 194, 146, 255),
    })

    sprites["esensi_bara.png"] = render_grid(ESENSI_BARA_GRID, {
        "O": OUTLINE,
        "W": (255, 246, 186, 255),
        "F": (252, 168, 44, 255),
        "R": (222, 68, 28, 255),
        "D": (124, 34, 26, 255),
    })

    # v1.4 hoes, rice seed & buckets
    sprites["cangkul_kayu.png"] = render_grid(HOE_GRID, wood_pal)
    for tier in ("batu", "tembaga", "besi"):
        hi, mid, dark, grip = tool_tiers[tier]
        sprites[f"cangkul_{tier}.png"] = render_grid(HOE_GRID, make_tool_palette(hi, mid, dark, grip))

    sprites["bibit_padi.png"] = render_grid(BIBIT_PADI_GRID, {
        "O": OUTLINE,
        "H": (252, 232, 126, 255),
        "Y": (224, 184, 72, 255),
        "D": (164, 122, 42, 255),
        "G": (108, 178, 68, 255),
    })

    sprites["ember_besi.png"] = render_grid(BUCKET_EMPTY_GRID, {
        "O": OUTLINE,
        "H": (228, 234, 240, 255),
        "M": (168, 178, 188, 255),
        "D": (96, 104, 114, 255),
    })

    sprites["ember_air.png"] = render_grid(BUCKET_FLUID_GRID, {
        "O": OUTLINE,
        "H": (228, 234, 240, 255),
        "M": (168, 178, 188, 255),
        "D": (104, 112, 124, 255),
        "W": (152, 232, 252, 255),
        "L": (46, 162, 218, 255),
    })

    sprites["ember_lava.png"] = render_grid(BUCKET_FLUID_GRID, {
        "O": OUTLINE,
        "H": (228, 234, 240, 255),
        "M": (168, 178, 188, 255),
        "D": (104, 112, 124, 255),
        "W": (255, 224, 96, 255),
        "L": (238, 92, 28, 255),
    })

    return sprites


def verify_all(items_dir: Path, expected_names: list[str]) -> None:
    assert len(expected_names) == 53, f"Expected 53 item sprites, got {len(expected_names)}"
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
