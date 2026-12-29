#!/usr/bin/env python3
"""Deterministic pixel-art UI asset generator for OurCraft (Voxel Nusantara Hangat).

Generates 15 crisp 16x16 RGBA PNG textures under assets/textures/ui/:
- 5 9-slice frames (4px corner margins): panel_frame, slot_idle, slot_active, slot_hover, pill_dark
- 10 HUD icons: hp, lapar, haus, suhu, stamina, pagi, siang, senja, malam, hujan
"""

from __future__ import annotations

import argparse
from pathlib import Path
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures" / "ui"

# Voxel Nusantara Hangat palette
T = (0, 0, 0, 0)
OUTLINE = (20, 14, 10, 255)
JATI_DARK = (32, 22, 15, 245)
JATI_MID = (48, 34, 23, 248)
JATI_HI = (78, 55, 36, 255)
JATI_LOW = (22, 15, 10, 255)

CANDI_DARK = (30, 27, 24, 236)
CANDI_MID = (44, 39, 35, 240)
CANDI_HI = (72, 65, 58, 255)
CANDI_LOW = (18, 16, 14, 255)

EMAS_BRIGHT = (248, 222, 126, 255)
EMAS_MID = (217, 182, 86, 255)
EMAS_DARK = (146, 112, 44, 255)

BAMBU_BRIGHT = (142, 214, 108, 255)
BAMBU_MID = (94, 155, 71, 255)
BAMBU_DARK = (54, 96, 42, 255)

PILL_BG = (28, 21, 16, 214)
PILL_BORDER = (132, 104, 52, 235)
PILL_HI = (176, 142, 74, 245)
PILL_SHADOW = (14, 10, 8, 240)


def _new_canvas() -> Image.Image:
    return Image.new("RGBA", (16, 16), T)


def _from_grid(rows: list[str], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), "Grid must be 16x16"
    img = _new_canvas()
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            px[x, y] = palette[ch]
    return img


def _build_panel_frame() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            on_outer = x == 0 or y == 0 or x == 15 or y == 15
            on_gold = x == 1 or y == 1 or x == 14 or y == 14
            on_bevel = x == 2 or y == 2 or x == 13 or y == 13
            if on_outer:
                px[x, y] = JATI_LOW
            elif on_gold:
                # Corner motif pixels use bright gold; top/left bright, bottom/right darker gold
                if (x in (1, 2, 13, 14) and y in (1, 14)) or (y in (1, 2, 13, 14) and x in (1, 14)):
                    px[x, y] = EMAS_BRIGHT if (x + y) <= 15 else EMAS_MID
                elif x == 1 or y == 1:
                    px[x, y] = EMAS_MID
                else:
                    px[x, y] = EMAS_DARK
            elif on_bevel:
                px[x, y] = JATI_HI if (x == 2 or y == 2) else JATI_LOW
            else:
                # Subtle horizontal wood-grain bands inside stretchable core
                px[x, y] = JATI_MID if (y % 2 == 0) else JATI_DARK
    # Corner woven-gold accent dot at (3,3), (12,3), (3,12), (12,12)
    for cx, cy in ((3, 3), (12, 3), (3, 12), (12, 12)):
        px[cx, cy] = EMAS_DARK
    return img


def _build_slot_idle() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = CANDI_LOW
            elif x == 1 or y == 1:
                px[x, y] = CANDI_LOW
            elif x == 14 or y == 14:
                px[x, y] = CANDI_HI
            elif x == 2 or y == 2:
                px[x, y] = (24, 21, 19, 240)
            else:
                px[x, y] = CANDI_DARK if (x + y) % 3 != 0 else CANDI_MID
    return img


def _build_slot_active() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JATI_LOW
            elif x == 1 or y == 1 or x == 14 or y == 14:
                px[x, y] = EMAS_BRIGHT if (x <= 2 or y <= 2) else EMAS_MID
            elif x == 2 or y == 2 or x == 13 or y == 13:
                px[x, y] = EMAS_DARK
            else:
                px[x, y] = (58, 50, 30, 246)
    # Corner shine pixels
    px[1, 1] = (255, 244, 186, 255)
    px[14, 1] = EMAS_BRIGHT
    px[1, 14] = EMAS_BRIGHT
    return img


def _build_slot_hover() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JATI_LOW
            elif x == 1 or y == 1 or x == 14 or y == 14:
                px[x, y] = BAMBU_BRIGHT if (x == 1 or y == 1) else BAMBU_MID
            elif x == 2 or y == 2 or x == 13 or y == 13:
                px[x, y] = BAMBU_DARK
            else:
                px[x, y] = (42, 48, 34, 242)
    return img


def _build_pill_dark() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = PILL_SHADOW
            elif x == 1 or y == 1:
                px[x, y] = PILL_HI
            elif x == 14 or y == 14:
                px[x, y] = PILL_BORDER
            else:
                px[x, y] = PILL_BG
    return img


def _build_hp() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "r": (218, 46, 46, 255),
        "d": (148, 22, 26, 255),
        "h": (255, 146, 134, 255),
    }
    return _from_grid(
        [
            "................",
            "..oooo....oooo..",
            ".orhhro..orrrro.",
            "orhhrrroorrrrrro",
            "orhrrrrrrrrrrrro",
            "orrrrrrrrrrrrrdo",
            "orrrrrrrrrrrrrdo",
            ".orrrrrrrrrrrdo.",
            "..orrrrrrrrrdo..",
            "...orrrrrrrdo...",
            "....orrrrrdo....",
            ".....orrrdo.....",
            "......ordo......",
            ".......oo.......",
            "................",
            "................",
        ],
        pal,
    )


def _build_lapar() -> Image.Image:
    # Steaming rice bowl (Nasi Hangat Nusantara)
    pal = {
        ".": T,
        "o": OUTLINE,
        "w": (248, 244, 228, 255),
        "s": (212, 204, 182, 255),
        "b": (172, 108, 48, 255),
        "d": (118, 68, 28, 255),
        "g": (235, 188, 78, 255),
    }
    return _from_grid(
        [
            "................",
            ".....o....o.....",
            "....ow...ow.....",
            ".....o....o.....",
            "....oooooooo....",
            "..oowwwwwwwwoo..",
            ".owwwwwwwwwsswo.",
            ".oooooooooooooo.",
            ".obggggggggggbo.",
            ".obbbbbbbbbbbdo.",
            "..obbbbbbbbbdo..",
            "...obbbbbbbdo...",
            "....ooddddoo....",
            ".....oooooo.....",
            "................",
            "................",
        ],
        pal,
    )


def _build_haus() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "b": (46, 168, 232, 255),
        "d": (24, 106, 168, 255),
        "h": (166, 232, 255, 255),
    }
    return _from_grid(
        [
            "................",
            ".......oo.......",
            "......obbo......",
            ".....obbbbo.....",
            ".....ohbbbo.....",
            "....ohhbbbbo....",
            "...ohbbbbbbdo...",
            "...ohbbbbbbdo...",
            "..ohbbbbbbbbdo..",
            "..obbbbbbbbbdo..",
            "..obbbbbbbbbdo..",
            "...obbbbbbbdo...",
            "....obbbbbdo....",
            ".....ooddoo.....",
            ".......oo.......",
            "................",
        ],
        pal,
    )


def _build_suhu() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "g": (216, 224, 226, 255),
        "r": (236, 98, 44, 255),
        "h": (255, 198, 120, 255),
        "d": (164, 46, 22, 255),
    }
    return _from_grid(
        [
            "................",
            "......oooo......",
            ".....oggggo.....",
            ".....ogrrgo.....",
            ".....ogrrgo.....",
            ".....ogrrgo.....",
            ".....ogrrgo.....",
            ".....ogrrgo.....",
            "....oogrrgoo....",
            "...orhhrrrrdo...",
            "...orrhrrrrdo...",
            "...orrrrrrrdo...",
            "....orrrrrdo....",
            ".....ooddoo.....",
            ".......oo.......",
            "................",
        ],
        pal,
    )


def _build_stamina() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "y": (222, 232, 72, 255),
        "h": (255, 255, 180, 255),
        "d": (158, 174, 34, 255),
    }
    return _from_grid(
        [
            "................",
            "........oooo....",
            ".......ohyyo....",
            "......ohyyo.....",
            ".....ohyyo......",
            "....ohyyoooo....",
            "...ohyyyyyyyo...",
            "...oooddyyyyo...",
            ".......oyydo....",
            "......oyydo.....",
            ".....oyydo......",
            "....oyydo.......",
            "...oyydo........",
            "...oooo.........",
            "................",
            "................",
        ],
        pal,
    )


def _build_pagi() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "y": (252, 212, 92, 255),
        "h": (255, 244, 176, 255),
        "g": (108, 172, 76, 255),
        "d": (62, 112, 44, 255),
    }
    return _from_grid(
        [
            "................",
            ".......oo.......",
            ".......oy.......",
            "...o........o...",
            "....o..oo..o....",
            ".....oohhoo.....",
            "....ohhyyyyo....",
            "...ohyyyyyyyo...",
            "..ooyyyyyyyyoo..",
            ".oooooooooooooo.",
            ".oggggggggggggo.",
            ".oddddddddddddo.",
            "..oooooooooooo..",
            "................",
            "................",
            "................",
        ],
        pal,
    )


def _build_siang() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "y": (252, 206, 56, 255),
        "h": (255, 246, 168, 255),
        "a": (232, 152, 32, 255),
    }
    return _from_grid(
        [
            "................",
            ".......yy.......",
            "..y....oo....y..",
            "...y..oooo..y...",
            "....oohhyyoo....",
            "...ohhyyyyyyo...",
            "..oohyyyyyyyoo..",
            ".yyoyyyyyyyyaoyy",
            "..ooyyyyyyyaoo..",
            "...oyyyyyyyao...",
            "....ooaaaaoo....",
            "...y..oooo..y...",
            "..y....oo....y..",
            ".......yy.......",
            "................",
            "................",
        ],
        pal,
    )


def _build_senja() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "r": (236, 106, 46, 255),
        "y": (252, 178, 72, 255),
        "p": (118, 54, 72, 255),
        "d": (68, 34, 48, 255),
    }
    return _from_grid(
        [
            "................",
            "................",
            "......oooo......",
            "....ooyyyyoo....",
            "...oyyyyyyyyo...",
            "..oyyyyrrrryyo..",
            "..orrrrrrrrrro..",
            ".oorrrrrrrrrroo.",
            ".oooooooooooooo.",
            ".oppppppppppppo.",
            ".oddddddddddddo.",
            "..oooooooooooo..",
            "................",
            "................",
            "................",
            "................",
        ],
        pal,
    )


def _build_malam() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "m": (236, 232, 184, 255),
        "s": (176, 176, 148, 255),
        "k": (255, 246, 174, 255),
    }
    return _from_grid(
        [
            "................",
            "............k...",
            ".....oooo.......",
            "...oommmmo......",
            "..ommmsooo......",
            "..ommo......k...",
            ".ommo...........",
            ".ommo...........",
            ".ommo...........",
            "..ommo....o.....",
            "..ommssooomo....",
            "...oommmmmmo....",
            ".....oooooo.....",
            "................",
            "................",
            "................",
        ],
        pal,
    )


def _build_hujan() -> Image.Image:
    pal = {
        ".": T,
        "o": OUTLINE,
        "c": (166, 182, 198, 255),
        "h": (214, 224, 236, 255),
        "d": (108, 124, 142, 255),
        "b": (88, 188, 248, 255),
    }
    return _from_grid(
        [
            "................",
            ".....ooooo......",
            "....ohhhhco.....",
            "..ooohccccooo...",
            ".ohcccccccccco..",
            ".occcccccccccdo.",
            ".oddddddddddddo.",
            "..oooooooooooo..",
            "................",
            "...b...b...b....",
            "..b...b...b.....",
            "....b...b...b...",
            "...b...b...b....",
            "................",
            "................",
            "................",
        ],
        pal,
    )


BUILDERS = {
    "panel_frame": _build_panel_frame,
    "slot_idle": _build_slot_idle,
    "slot_active": _build_slot_active,
    "slot_hover": _build_slot_hover,
    "pill_dark": _build_pill_dark,
    "hp": _build_hp,
    "lapar": _build_lapar,
    "haus": _build_haus,
    "suhu": _build_suhu,
    "stamina": _build_stamina,
    "pagi": _build_pagi,
    "siang": _build_siang,
    "senja": _build_senja,
    "malam": _build_malam,
    "hujan": _build_hujan,
}


def generate_all() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, fn in BUILDERS.items():
        img = fn()
        img.save(OUT_DIR / f"{name}.png", format="PNG")


def self_check() -> None:
    if len(BUILDERS) != 15:
        raise SystemExit(f"FAIL: expected 15 builders, got {len(BUILDERS)}")
    for name, fn in BUILDERS.items():
        path = OUT_DIR / f"{name}.png"
        if not path.is_file():
            raise SystemExit(f"FAIL: missing {path}")
        disk_img = Image.open(path)
        if disk_img.size != (16, 16) or disk_img.mode != "RGBA":
            raise SystemExit(f"FAIL: {name}.png invalid size/mode {disk_img.size} {disk_img.mode}")
        expected_img = fn()
        if disk_img.tobytes() != expected_img.tobytes():
            raise SystemExit(f"FAIL: {name}.png out of sync with generator")
        if disk_img.getchannel("A").getbbox() is None:
            raise SystemExit(f"FAIL: {name}.png is completely transparent")
    print("OK: 15 UI pixel-art assets verified (16x16 RGBA)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate OurCraft Nusantara UI pixel-art assets")
    parser.add_argument("--self-check", action="store_true", help="Verify generated PNG assets")
    args = parser.parse_args()
    if args.self_check:
        self_check()
    else:
        generate_all()
        self_check()


if __name__ == "__main__":
    main()
