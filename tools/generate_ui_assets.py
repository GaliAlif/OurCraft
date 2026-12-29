#!/usr/bin/env python3
"""Deterministic pixel-art UI asset generator for OurCraft (Jati-Rimba & Kuningan Antik).

Generates 26 crisp RGBA PNG textures under assets/textures/ui/:
- 5 re-themed 9-slice frames (16x16, 4px corner margins): panel_frame, slot_idle, slot_active, slot_hover, pill_dark
- 10 preserved HUD icons (16x16): hp, lapar, haus, suhu, stamina, pagi, siang, senja, malam, hujan
- 10 new frame/dock/tab textures (16x16): header_bar, slot_socket, dock_frame, dock_divider, dock_medallion,
  tab_tas, tab_craft, tab_equip, tab_skill, tab_pause
- 1 Nusantara adventurer silhouette (32x48): player_paperdoll
"""

from __future__ import annotations

import argparse
from pathlib import Path
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "textures" / "ui"

# Preserved outline constant for the 10 legacy HUD icons (kept byte-identical)
T = (0, 0, 0, 0)
OUTLINE = (20, 14, 10, 255)

# Jati-Rimba & Kuningan Antik palette (v1.2)
JR_OUTLINE = (5, 7, 8, 255)            # #050708
RIMBA = (27, 49, 32, 247)              # #1B3120 (alpha 0.97)
RIMBA_SOLID = (27, 49, 32, 255)        # #1B3120
RIMBA_HI = (43, 75, 48, 255)           # #2B4B30
RIMBA_LOW = (16, 30, 19, 255)
RIMBA_TOP = (34, 60, 39, 250)

CHARCOAL = (13, 17, 16, 245)           # #0D1110 (alpha 0.96)
CHARCOAL_ALT = (17, 22, 20, 245)
CHARCOAL_SOLID = (13, 17, 16, 255)

SLOT_SLATE = (45, 50, 51, 255)         # #2D3233
SLOT_SLATE_LOW = (26, 30, 31, 255)
SLOT_SLATE_MID_LOW = (34, 38, 39, 255)
SLOT_SLATE_MID_HI = (54, 60, 62, 255)
SLOT_SLATE_HI = (68, 75, 77, 255)      # #444B4D

KUNINGAN_SPEC = (255, 240, 180, 255)
KUNINGAN_BRIGHT = (242, 212, 124, 255)
KUNINGAN = (212, 175, 82, 255)         # #D4AF52
KUNINGAN_DIM = (146, 116, 51, 255)     # #927433

BAMBU_BRIGHT = (142, 214, 108, 255)
BAMBU_MID = (94, 155, 71, 255)
BAMBU_DARK = (54, 96, 42, 255)


def _new_canvas() -> Image.Image:
    return Image.new("RGBA", (16, 16), T)


def _from_grid(rows: list[str], palette: dict[str, tuple[int, int, int, int]], width: int = 16, height: int = 16) -> Image.Image:
    assert len(rows) == height and all(len(r) == width for r in rows), f"Grid must be {width}x{height}"
    img = Image.new("RGBA", (width, height), T)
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
            on_rim = x == 1 or y == 1 or x == 14 or y == 14
            on_brass = x == 2 or y == 2 or x == 13 or y == 13
            on_bevel = x == 3 or y == 3 or x == 12 or y == 12
            if on_outer:
                px[x, y] = JR_OUTLINE
            elif on_rim:
                px[x, y] = RIMBA_HI if (x == 1 or y == 1) else RIMBA_LOW
            elif on_brass:
                if (x in (2, 13)) and (y in (2, 13)):
                    px[x, y] = KUNINGAN_BRIGHT if (x + y) <= 15 else KUNINGAN
                elif x == 2 or y == 2:
                    px[x, y] = KUNINGAN
                else:
                    px[x, y] = KUNINGAN_DIM
            elif on_bevel:
                px[x, y] = RIMBA_HI if (x == 3 or y == 3) else RIMBA_LOW
            else:
                px[x, y] = CHARCOAL if (y % 2 == 0) else CHARCOAL_ALT
    for cx, cy in ((3, 3), (12, 3), (3, 12), (12, 12)):
        px[cx, cy] = KUNINGAN_DIM
    return img


def _build_slot_idle() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif x == 1 or y == 1:
                px[x, y] = SLOT_SLATE_LOW
            elif x == 14 or y == 14:
                px[x, y] = SLOT_SLATE_HI
            elif x == 2 or y == 2:
                px[x, y] = SLOT_SLATE_MID_LOW
            elif x == 13 or y == 13:
                px[x, y] = SLOT_SLATE_MID_HI
            else:
                px[x, y] = SLOT_SLATE
    return img


def _build_slot_active() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif x == 1 or y == 1 or x == 14 or y == 14:
                px[x, y] = KUNINGAN_BRIGHT if (x <= 2 or y <= 2) else KUNINGAN
            elif x == 2 or y == 2 or x == 13 or y == 13:
                px[x, y] = KUNINGAN_DIM
            else:
                px[x, y] = (30, 34, 24, 250)
    px[1, 1] = KUNINGAN_SPEC
    px[14, 1] = KUNINGAN_BRIGHT
    px[1, 14] = KUNINGAN_BRIGHT
    return img


def _build_slot_hover() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif x == 1 or y == 1 or x == 14 or y == 14:
                px[x, y] = BAMBU_BRIGHT if (x == 1 or y == 1) else BAMBU_MID
            elif x == 2 or y == 2 or x == 13 or y == 13:
                px[x, y] = BAMBU_DARK
            else:
                px[x, y] = (34, 46, 34, 246)
    return img


def _build_pill_dark() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif x == 1 or y == 1:
                px[x, y] = KUNINGAN
            elif x == 14 or y == 14:
                px[x, y] = KUNINGAN_DIM
            else:
                px[x, y] = CHARCOAL
    px[1, 1] = KUNINGAN_BRIGHT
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


def _build_header_bar() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif y == 14:
                px[x, y] = KUNINGAN
            elif y == 13:
                px[x, y] = KUNINGAN_DIM
            elif y == 1 or x == 1:
                px[x, y] = RIMBA_HI
            elif x == 14:
                px[x, y] = RIMBA_LOW
            elif y in (2, 3, 4):
                px[x, y] = RIMBA_TOP
            else:
                px[x, y] = RIMBA
    for cx, cy in ((2, 2), (13, 2), (2, 12), (13, 12)):
        px[cx, cy] = KUNINGAN_DIM
    px[1, 14] = KUNINGAN_BRIGHT
    return img


def _build_slot_socket() -> Image.Image:
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "g": KUNINGAN_DIM,
        "b": KUNINGAN,
        "h": KUNINGAN_BRIGHT,
        "r": RIMBA_SOLID,
        "s": SLOT_SLATE_LOW,
        "k": SLOT_SLATE_HI,
        "c": CHARCOAL_SOLID,
    }
    return _from_grid(
        [
            ".oooooooooooooo.",
            "obbbbbbbbbbbbbgo",
            "obhssggggggssgbo",
            "obscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogscccccccccckgo",
            "ogskkkkkkkkkkkgo",
            "ogbsgkkkkkkgsbgo",
            "oggggggggggggggo",
            ".oooooooooooooo.",
        ],
        pal,
    )


def _build_dock_frame() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    for y in range(16):
        for x in range(16):
            if x == 0 or y == 0 or x == 15 or y == 15:
                px[x, y] = JR_OUTLINE
            elif y == 1:
                px[x, y] = KUNINGAN
            elif y == 14:
                px[x, y] = KUNINGAN_DIM
            elif x == 1:
                px[x, y] = KUNINGAN
            elif x == 14:
                px[x, y] = KUNINGAN_DIM
            elif y == 2 or x == 2:
                px[x, y] = RIMBA_HI
            elif y == 13 or x == 13:
                px[x, y] = RIMBA_LOW
            elif y == 3:
                px[x, y] = RIMBA_LOW
            else:
                px[x, y] = CHARCOAL if (y % 2 == 0) else CHARCOAL_ALT
    px[1, 1] = KUNINGAN_SPEC
    px[14, 1] = KUNINGAN_BRIGHT
    px[1, 14] = KUNINGAN
    for cx, cy in ((3, 3), (12, 3), (3, 12), (12, 12)):
        px[cx, cy] = KUNINGAN_BRIGHT if (cx + cy) < 15 else KUNINGAN
    return img


def _build_dock_divider() -> Image.Image:
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "d": KUNINGAN_DIM,
        "b": KUNINGAN,
        "h": KUNINGAN_BRIGHT,
        "r": RIMBA_SOLID,
        "l": RIMBA_HI,
    }
    return _from_grid(
        [
            "................",
            "......ohho......",
            "......obbo......",
            "......oddo......",
            "......oddo......",
            ".....ohhbbo.....",
            "....ohbrrbdo....",
            "...ohbrllrddo...",
            "...odbrrrbddo...",
            "....odbrrbdo....",
            ".....odbbdo.....",
            "......oddo......",
            "......oddo......",
            "......obbo......",
            "......oddo......",
            "................",
        ],
        pal,
    )


def _build_dock_medallion() -> Image.Image:
    img = _new_canvas()
    px = img.load()
    cx = 7.5
    cy = 7.5
    for y in range(16):
        for x in range(16):
            dx = x - cx
            dy = y - cy
            dist = (dx * dx + dy * dy) ** 0.5
            if dist > 7.85:
                px[x, y] = T
            elif dist > 6.75:
                px[x, y] = JR_OUTLINE
            elif dist > 5.45:
                if dx + dy < -2.2:
                    px[x, y] = KUNINGAN_BRIGHT
                elif dx + dy <= 2.2:
                    px[x, y] = KUNINGAN
                else:
                    px[x, y] = KUNINGAN_DIM
            elif dist > 4.65:
                px[x, y] = RIMBA_LOW
            else:
                if dx + dy < -2.0:
                    px[x, y] = RIMBA_HI
                elif dist > 3.1:
                    px[x, y] = RIMBA_SOLID
                else:
                    px[x, y] = CHARCOAL_SOLID
    # Cardinal brass clasp studs
    for sx, sy, col in (
        (7, 1, KUNINGAN_SPEC), (8, 1, KUNINGAN_BRIGHT),
        (1, 7, KUNINGAN_BRIGHT), (1, 8, KUNINGAN),
        (14, 7, KUNINGAN), (14, 8, KUNINGAN_DIM),
        (7, 14, KUNINGAN), (8, 14, KUNINGAN_DIM),
    ):
        px[sx, sy] = col
    return img


def _build_tab_tas() -> Image.Image:
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "l": (164, 108, 56, 255),
        "h": (204, 148, 86, 255),
        "d": (106, 66, 32, 255),
        "g": KUNINGAN,
        "k": KUNINGAN_BRIGHT,
    }
    return _from_grid(
        [
            "................",
            ".....oooooo.....",
            "....ollllllo....",
            "....o..oo..o....",
            "..oooooooooooo..",
            ".ohhhhhhhhhhhlo.",
            ".ohlllllllllldo.",
            ".olllookkoolldo.",
            ".odlloggggolddo.",
            ".ollloggggolddo.",
            ".ollllooooolldo.",
            ".ollllllllllldo.",
            ".odlllllllllddo.",
            "..oddddddddddo..",
            "...oooooooooo...",
            "................",
        ],
        pal,
    )


def _build_tab_craft() -> Image.Image:
    # Blacksmith forging hammer with teak handle & brass collar
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "h": (206, 218, 224, 255),
        "s": (132, 146, 154, 255),
        "d": (76, 86, 94, 255),
        "g": KUNINGAN,
        "w": (166, 114, 62, 255),
        "b": (108, 70, 36, 255),
    }
    return _from_grid(
        [
            "................",
            ".....ooooo......",
            "....ohhhhho.....",
            "...ohhhhhhso....",
            "...osssssssdo...",
            "....ooodggoo....",
            "......ogwgo.....",
            ".....owwbo......",
            "....owwbo.......",
            "...owwbo..ooo...",
            "..owwbo..ogggo..",
            ".owwbo..ossddo..",
            ".owbo..oossddoo.",
            "..oo...oooooooo.",
            "................",
            "................",
        ],
        pal,
    )


def _build_tab_equip() -> Image.Image:
    # Nusantara shield crest (perisai) with antique brass trim & rimba core
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "k": KUNINGAN_BRIGHT,
        "g": KUNINGAN,
        "d": KUNINGAN_DIM,
        "r": RIMBA_HI,
        "m": RIMBA_SOLID,
        "l": RIMBA_LOW,
    }
    return _from_grid(
        [
            "................",
            ".......oo.......",
            "...ooookkoooo...",
            "..okkgggggggdo..",
            "..okgrmmmmgddo..",
            "..okgrrggmmddo..",
            "..okgrmkkmmddo..",
            "..okgrmkkmmddo..",
            "...ogrmggmmgo...",
            "...ogrmllmmgo...",
            "....ogmllmgo....",
            ".....ogllgo.....",
            "......ogdo......",
            ".......oo.......",
            "................",
            "................",
        ],
        pal,
    )


def _build_tab_skill() -> Image.Image:
    # 4-point Nusantara golden mastery star
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "s": KUNINGAN_SPEC,
        "k": KUNINGAN_BRIGHT,
        "g": KUNINGAN,
        "d": KUNINGAN_DIM,
        "r": RIMBA_HI,
    }
    return _from_grid(
        [
            "................",
            ".......oo.......",
            "......okko......",
            "......okgo......",
            ".....oskggo.....",
            "...o.oskggo.o...",
            "..oookkssggooo..",
            ".okkssskssgggdo.",
            ".odggggkggggddo.",
            "..ooodggggdooo..",
            "...o.oggddo.o...",
            ".....oggddo.....",
            "......oddo......",
            "......oddo......",
            ".......oo.......",
            "................",
        ],
        pal,
    )


def _build_tab_pause() -> Image.Image:
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        "k": KUNINGAN_BRIGHT,
        "g": KUNINGAN,
        "d": KUNINGAN_DIM,
    }
    return _from_grid(
        [
            "................",
            "................",
            "..ooooo..ooooo..",
            "..okggo..okggo..",
            "..okggo..okggo..",
            "..okggo..okggo..",
            "..ogggo..ogggo..",
            "..ogggo..ogggo..",
            "..ogggo..ogggo..",
            "..oggdo..oggdo..",
            "..oggdo..oggdo..",
            "..oggdo..oggdo..",
            "..odddo..odddo..",
            "..ooooo..ooooo..",
            "................",
            "................",
        ],
        pal,
    )


PAPERDOLL_NAME = "player_paperdoll"


def _build_paperdoll() -> Image.Image:
    # 32x48 Nusantara adventurer silhouette:
    # caping bamboo hat, terracotta headband, warm skin, woven rimba vest with brass trim,
    # red-gold ikat sarung wrap, dark slate trousers, sturdy leather boots.
    pal = {
        ".": T,
        "o": JR_OUTLINE,
        # Caping (woven bamboo hat)
        "h": (228, 197, 120, 255),
        "c": (196, 158, 78, 255),
        "C": (146, 110, 48, 255),
        # Headband / ikat accent
        "i": (176, 62, 46, 255),
        "I": (126, 40, 30, 255),
        # Skin
        "s": (224, 166, 118, 255),
        "S": (196, 134, 90, 255),
        "w": (152, 96, 60, 255),
        "e": (24, 18, 16, 255),
        # Inner shirt & vest
        "t": (232, 220, 192, 255),
        "v": (43, 75, 48, 255),
        "V": (27, 49, 32, 255),
        "g": KUNINGAN,
        "G": KUNINGAN_BRIGHT,
        "d": KUNINGAN_DIM,
        # Sarung / waistband
        "r": (172, 68, 52, 255),
        "R": (120, 42, 34, 255),
        # Trousers & boots
        "p": (66, 62, 56, 255),
        "P": (44, 41, 37, 255),
        "b": (82, 58, 40, 255),
        "B": (48, 34, 23, 255),
    }
    rows = [
        "................................",  # 0
        "..............oooo..............",  # 1
        "............oohhhhoo............",  # 2
        "..........oohhchhccCoo..........",  # 3
        "........oohhchhhchccCCoo........",  # 4
        "......oohhchhhhchhccCCCCoo......",  # 5
        "....oohhchhchhhhchchccCCCCoo....",  # 6
        "...oCCCCCCCCCCCCCCCCCCCCCCCCo...",  # 7
        "....oooooooooooooooooooooooo....",  # 8
        "..........oiiiiiiiiIIo..........",  # 9
        "..........oiigiiiigIIo..........",  # 10
        "..........osssssssSSwo..........",  # 11
        "..........osessssSeSwo..........",  # 12
        "..........ossssssssSwo..........",  # 13
        "..........oSSssswSSwwo..........",  # 14
        "...........owSSSSSSwo...........",  # 15
        "............oooooooo............",  # 16
        "..........oovsttttswVoo.........",  # 17
        "........oovvvgttttgVVVoo........",  # 18
        ".......oovvvvgttttgVVVVoo.......",  # 19
        "......oovvvvvgttttgVVVVVoo......",  # 20
        "......oovvvvVgGttGgVVVVVoo......",  # 21
        ".....oossovvvVgttgVVVvoSsoo.....",  # 22
        ".....oossovvvVgttgVVVvoSsoo.....",  # 23
        ".....oossovvvVggGgVVVvoSsoo.....",  # 24
        ".....oossovvvVddddVVVvoSsoo.....",  # 25
        ".....ogggo.orrrrrrrRo.odddo.....",  # 26
        ".....oSSso.orgrggrgRo.owwwo.....",  # 27
        ".....oSSwo.orrRRRRRRo.owwwo.....",  # 28
        "......oooo.oRRrrrrrRo.oooo......",  # 29
        "...........oRrggrgrRo...........",  # 30
        "...........oRRRRRRRRo...........",  # 31
        "...........opppooPPpo...........",  # 32
        "...........opppooPPpo...........",  # 33
        "...........opppooPPpo...........",  # 34
        "...........opppooPPpo...........",  # 35
        "...........opPPooPPpo...........",  # 36
        "...........opPPooPPpo...........",  # 37
        "...........opPPooPPpo...........",  # 38
        "...........opPPooPPpo...........",  # 39
        "...........ogggoodddo...........",  # 40
        "..........obbbboobBBBo..........",  # 41
        "..........obbbboobBBBo..........",  # 42
        ".........obbbbboobBBBBo.........",  # 43
        ".........oBBBBBoobBBBBo.........",  # 44
        "..........ooooo..ooooo..........",  # 45
        "................................",  # 46
        "................................",  # 47
    ]
    return _from_grid(rows, pal, width=32, height=48)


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
    "header_bar": _build_header_bar,
    "slot_socket": _build_slot_socket,
    "dock_frame": _build_dock_frame,
    "dock_divider": _build_dock_divider,
    "dock_medallion": _build_dock_medallion,
    "tab_tas": _build_tab_tas,
    "tab_craft": _build_tab_craft,
    "tab_equip": _build_tab_equip,
    "tab_skill": _build_tab_skill,
    "tab_pause": _build_tab_pause,
}


def generate_all() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, fn in BUILDERS.items():
        img = fn()
        img.save(OUT_DIR / f"{name}.png", format="PNG")
    paperdoll = _build_paperdoll()
    paperdoll.save(OUT_DIR / f"{PAPERDOLL_NAME}.png", format="PNG")


def self_check() -> None:
    if len(BUILDERS) != 25:
        raise SystemExit(f"FAIL: expected 25 16x16 builders, got {len(BUILDERS)}")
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

    pd_path = OUT_DIR / f"{PAPERDOLL_NAME}.png"
    if not pd_path.is_file():
        raise SystemExit(f"FAIL: missing {pd_path}")
    pd_disk = Image.open(pd_path)
    if pd_disk.size != (32, 48) or pd_disk.mode != "RGBA":
        raise SystemExit(f"FAIL: {PAPERDOLL_NAME}.png invalid size/mode {pd_disk.size} {pd_disk.mode}")
    pd_expected = _build_paperdoll()
    if pd_disk.tobytes() != pd_expected.tobytes():
        raise SystemExit(f"FAIL: {PAPERDOLL_NAME}.png out of sync with generator")
    if pd_disk.getchannel("A").getbbox() is None:
        raise SystemExit(f"FAIL: {PAPERDOLL_NAME}.png is completely transparent")
    for cx, cy in ((0, 0), (31, 0), (0, 47), (31, 47)):
        if pd_disk.getpixel((cx, cy))[3] != 0:
            raise SystemExit(f"FAIL: {PAPERDOLL_NAME}.png corner ({cx},{cy}) must be transparent")
    print("OK: 26 UI pixel-art assets verified (25x 16x16 + 1x 32x48 RGBA)")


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
