#!/usr/bin/env python3
"""Generate padded 16x16 procedural pixel-art atlas for OurCraft v1.1.

Atlas layout matches BlockRegistry:
  8x16 slots, each slot 18x18 px (16x16 inner art + 1px extruded border) -> 144x288 RGBA PNG.
"""
from __future__ import annotations

import argparse
import os
import random
from pathlib import Path
from PIL import Image

GRID_COLS = 8
GRID_ROWS = 16
TILE_INNER = 16
TILE_PAD = 1
SLOT_SIZE = TILE_INNER + 2 * TILE_PAD  # 18
ATLAS_W = GRID_COLS * SLOT_SIZE  # 144
ATLAS_H = GRID_ROWS * SLOT_SIZE  # 288

CUTOUT_TILES = {9, 14, 20, 32, 34, 40, 54, 58, 60, 68, 69, 70, 71}
TRANSLUCENT_TILES = {6, 51}
ALL_TILES = list(range(72))
OPAQUE_TILES = set(ALL_TILES) - CUTOUT_TILES - TRANSLUCENT_TILES


def clamp_byte(v: float) -> int:
    return max(0, min(255, int(round(v))))


def jitter(rng: random.Random, rgb: tuple[int, int, int], amt: int) -> tuple[int, int, int, int]:
    d = rng.randint(-amt, amt)
    return (
        clamp_byte(rgb[0] + d + rng.randint(-3, 3)),
        clamp_byte(rgb[1] + d + rng.randint(-3, 3)),
        clamp_byte(rgb[2] + d + rng.randint(-3, 3)),
        255,
    )


def make_ore_tile(rng: random.Random, stone: tuple[int, int, int], ore: tuple[int, int, int], sparkle: tuple[int, int, int]) -> Image.Image:
    img = Image.new("RGBA", (TILE_INNER, TILE_INNER), (0, 0, 0, 0))
    px = img.load()
    veins = set()
    for _ in range(7):
        vx = rng.randint(2, 13)
        vy = rng.randint(2, 13)
        for dx, dy in [(0, 0), (1, 0), (0, 1), (rng.choice([-1, 1]), 0)]:
            if 1 <= vx + dx <= 14 and 1 <= vy + dy <= 14:
                veins.add((vx + dx, vy + dy))
    for y in range(16):
        for x in range(16):
            if (x, y) in veins:
                c = sparkle if rng.random() < 0.3 else ore
                px[x, y] = jitter(rng, c, 9)
            else:
                base = (stone[0] - 16, stone[1] - 16, stone[2] - 16) if rng.random() < 0.16 else stone
                px[x, y] = jitter(rng, base, 7)
    return img


def make_tile(tile_id: int) -> Image.Image:
    rng = random.Random(1000 + tile_id * 97)
    img = Image.new("RGBA", (TILE_INNER, TILE_INNER), (0, 0, 0, 0))
    px = img.load()

    if tile_id == 0:  # batu_dasar
        for y in range(16):
            for x in range(16):
                base = (42, 42, 46) if (x + y * 3) % 5 != 0 else (26, 26, 30)
                px[x, y] = jitter(rng, base, 10)
    elif tile_id == 1:  # batu
        for y in range(16):
            for x in range(16):
                base = (132, 128, 122)
                if (y % 4 == 0 and (x + y) % 5 == 0) or rng.random() < 0.14:
                    base = (108, 104, 99)
                elif rng.random() < 0.12:
                    base = (150, 146, 138)
                px[x, y] = jitter(rng, base, 8)
    elif tile_id == 2:  # tanah
        for y in range(16):
            for x in range(16):
                base = (122, 82, 52)
                if rng.random() < 0.18:
                    base = (96, 62, 38)
                elif rng.random() < 0.10:
                    base = (146, 104, 68)
                px[x, y] = jitter(rng, base, 9)
    elif tile_id == 3:  # rumput_atas
        for y in range(16):
            for x in range(16):
                base = (86, 158, 62)
                if rng.random() < 0.22:
                    base = (68, 136, 48)
                elif rng.random() < 0.16:
                    base = (114, 178, 72)
                px[x, y] = jitter(rng, base, 8)
    elif tile_id == 4:  # rumput_samping
        fringe = [rng.randint(3, 6) for _ in range(16)]
        for y in range(16):
            for x in range(16):
                if y < fringe[x]:
                    base = (84, 154, 58) if y < fringe[x] - 1 else (64, 126, 46)
                    px[x, y] = jitter(rng, base, 8)
                else:
                    base = (122, 82, 52) if rng.random() > 0.16 else (98, 64, 40)
                    px[x, y] = jitter(rng, base, 8)
    elif tile_id == 5:  # pasir
        for y in range(16):
            for x in range(16):
                base = (222, 202, 148)
                if (x + y * 2) % 7 == 0:
                    base = (204, 184, 130)
                elif rng.random() < 0.12:
                    base = (236, 218, 168)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 6:  # air
        for y in range(16):
            for x in range(16):
                wave = (x + y * 2) % 8 < 2
                base = (56, 178, 198) if wave else (36, 146, 176)
                c = jitter(rng, base, 6)
                px[x, y] = (c[0], c[1], c[2], 175)
    elif tile_id == 7:  # kayu_tropis_samping
        for y in range(16):
            for x in range(16):
                ridge = x % 4 == 0
                base = (88, 56, 34) if ridge else (112, 74, 44)
                if rng.random() < 0.14:
                    base = (74, 46, 28)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 8:  # kayu_tropis_atas
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                if d > 6.6:
                    base = (88, 56, 34)
                elif int(d) % 2 == 0:
                    base = (178, 136, 86)
                else:
                    base = (152, 112, 68)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 9:  # daun_tropis
        for y in range(16):
            for x in range(16):
                if rng.random() < 0.18 and (x + y) % 3 == 0:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    base = (52, 128, 44) if rng.random() < 0.55 else (76, 152, 54)
                    if rng.random() < 0.15:
                        base = (38, 102, 34)
                    px[x, y] = jitter(rng, base, 8)
    elif tile_id == 10:  # papan_kayu
        for y in range(16):
            for x in range(16):
                if y % 4 == 0 or (y // 4 % 2 == 0 and x == 8) or (y // 4 % 2 == 1 and x == 0):
                    base = (118, 82, 46)
                else:
                    base = (176, 132, 78) if (y % 4 != 3) else (154, 112, 64)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 11:  # kerikil
        palette = [(134, 130, 126), (112, 106, 102), (156, 150, 144), (94, 90, 88)]
        for y in range(16):
            for x in range(16):
                base = palette[(x // 2 + y * 3 + rng.randint(0, 2)) % len(palette)]
                px[x, y] = jitter(rng, base, 9)
    elif tile_id == 12:  # kayu_kelapa_samping (horizontal rings)
        for y in range(16):
            for x in range(16):
                ring = (y % 4 == 0)
                base = (112, 92, 68) if ring else (146, 122, 88)
                if (x + y) % 7 == 0:
                    base = (98, 80, 58)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 13:  # kayu_kelapa_atas
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                base = (112, 92, 68) if d > 6.4 else ((192, 168, 124) if int(d) % 2 == 0 else (168, 142, 102))
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 14:  # daun_kelapa (bright palm fronds)
        for y in range(16):
            for x in range(16):
                if (x + y * 2) % 5 == 0 and rng.random() < 0.6:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    base = (78, 162, 54) if (x + y) % 2 == 0 else (56, 134, 44)
                    px[x, y] = jitter(rng, base, 7)
    elif tile_id == 15:  # buah_kelapa
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                if d < 5.5:
                    base = (106, 142, 48) if y < 10 else (92, 66, 38)
                else:
                    base = (74, 98, 34)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 16:  # rumput_rawa_atas
        for y in range(16):
            for x in range(16):
                base = (58, 104, 52) if rng.random() < 0.6 else (72, 118, 56)
                if rng.random() < 0.14:
                    base = (48, 78, 44)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 17:  # rumput_rawa_samping
        fringe = [rng.randint(3, 6) for _ in range(16)]
        for y in range(16):
            for x in range(16):
                if y < fringe[x]:
                    px[x, y] = jitter(rng, (58, 104, 52), 7)
                else:
                    px[x, y] = jitter(rng, (76, 62, 48), 7)
    elif tile_id == 18:  # lumpur
        for y in range(16):
            for x in range(16):
                base = (76, 62, 48) if rng.random() > 0.22 else (58, 48, 38)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 19:  # tanah_liat
        for y in range(16):
            for x in range(16):
                base = (146, 152, 162) if rng.random() > 0.18 else (130, 136, 146)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 20:  # bambu (cutout cross stalks)
        stalks = [(3, 5), (7, 9), (11, 13)]
        for y in range(16):
            for x in range(16):
                in_stalk = False
                for x0, x1 in stalks:
                    if x0 <= x <= x1:
                        in_stalk = True
                        node = (y % 6 == 0)
                        base = (142, 174, 72) if node else ((84, 156, 52) if x == x0 + 1 else (62, 128, 42))
                        px[x, y] = jitter(rng, base, 6)
                        break
                if not in_stalk:
                    # Small bamboo side leaves
                    if (y in (3, 4, 10, 11) and x in (2, 6, 10, 14)):
                        px[x, y] = jitter(rng, (94, 168, 56), 6)
                    else:
                        px[x, y] = (0, 0, 0, 0)
    elif tile_id == 21:  # batu_vulkanik (dark basalt)
        for y in range(16):
            for x in range(16):
                base = (64, 58, 58)
                if rng.random() < 0.16:
                    base = (48, 44, 46)
                elif rng.random() < 0.10:
                    base = (82, 74, 72)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 22:  # abu_vulkanik
        for y in range(16):
            for x in range(16):
                base = (128, 124, 122) if rng.random() > 0.25 else (104, 100, 98)
                if rng.random() < 0.12:
                    base = (154, 148, 144)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 23:  # obsidian
        for y in range(16):
            for x in range(16):
                base = (30, 22, 42)
                if (x + y * 2) % 7 == 0:
                    base = (58, 38, 82)
                elif rng.random() < 0.15:
                    base = (20, 14, 28)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 24:  # lava
        for y in range(16):
            for x in range(16):
                v = (x * 3 + y * 5) % 11
                if v < 3:
                    base = (255, 224, 92)
                elif v < 7:
                    base = (246, 122, 24)
                else:
                    base = (196, 48, 16)
                px[x, y] = jitter(rng, base, 8)
    elif tile_id == 25:  # batu_bara
        return make_ore_tile(rng, (124, 120, 116), (34, 34, 38), (52, 52, 58))
    elif tile_id == 26:  # bijih_tembaga
        return make_ore_tile(rng, (124, 120, 116), (198, 114, 62), (82, 168, 142))
    elif tile_id == 27:  # bijih_besi
        return make_ore_tile(rng, (124, 120, 116), (206, 174, 144), (232, 206, 178))
    elif tile_id == 28:  # batu_pusaka
        return make_ore_tile(rng, (64, 58, 62), (48, 204, 148), (248, 212, 74))
    elif tile_id == 29:  # rumput_kering_atas
        for y in range(16):
            for x in range(16):
                base = (176, 162, 72) if rng.random() < 0.6 else (152, 144, 62)
                if rng.random() < 0.14:
                    base = (196, 180, 86)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 30:  # rumput_kering_samping
        fringe = [rng.randint(3, 5) for _ in range(16)]
        for y in range(16):
            for x in range(16):
                if y < fringe[x]:
                    px[x, y] = jitter(rng, (172, 158, 70), 7)
                else:
                    px[x, y] = jitter(rng, (122, 82, 52), 8)
    elif tile_id == 31:  # tanah_subur
        for y in range(16):
            for x in range(16):
                furrow = (y % 4 == 0)
                base = (68, 46, 30) if furrow else (94, 64, 40)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 32:  # padi_liar (cutout cross stalks)
        for y in range(16):
            for x in range(16):
                col = x % 4
                if col == 1 and y >= 4:
                    base = (224, 194, 72) if y < 9 else (96, 148, 52)
                    px[x, y] = jitter(rng, base, 7)
                elif col == 2 and y in (5, 6, 7):
                    px[x, y] = jitter(rng, (238, 208, 86), 7)
                elif col == 3 and y >= 9:
                    px[x, y] = jitter(rng, (82, 136, 46), 7)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 33:  # kayu_akasia_samping
        for y in range(16):
            for x in range(16):
                ridge = (x + y // 3) % 4 == 0
                base = (102, 92, 82) if ridge else (126, 114, 102)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 34:  # daun_akasia (olive cutout)
        for y in range(16):
            for x in range(16):
                if rng.random() < 0.22 and (x + y) % 3 == 0:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    base = (118, 146, 54) if rng.random() < 0.6 else (94, 124, 46)
                    px[x, y] = jitter(rng, base, 7)
    elif tile_id == 35:  # kayu_akasia_atas
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                base = (104, 92, 82) if d > 6.5 else ((184, 116, 76) if int(d) % 2 == 0 else (158, 96, 62))
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 36:  # api_unggun_atas (glowing embers + crossed logs)
        for y in range(16):
            for x in range(16):
                d = ((x - 7.5) ** 2 + (y - 7.5) ** 2) ** 0.5
                if d > 6.4:
                    base = (112, 108, 104)  # stone ring
                elif abs(x - y) <= 1 or abs(x + y - 15) <= 1:
                    base = (76, 46, 26) if d > 2.5 else (255, 198, 62)  # charred logs + hot core
                elif d < 3.6:
                    base = (255, 226, 98)
                else:
                    base = (242, 108, 24) if (x + y) % 2 == 0 else (186, 48, 16)
                px[x, y] = jitter(rng, base, 8)
    elif tile_id == 37:  # api_unggun_samping (stone hearth + logs + ember glow)
        for y in range(16):
            for x in range(16):
                if y >= 11:
                    base = (116, 112, 108) if (x + y) % 3 != 0 else (92, 88, 86)  # stone base
                elif y >= 6:
                    if y in (7, 8) and 4 <= x <= 11 and (x + y) % 2 == 0:
                        base = (248, 128, 28)  # ember slits between logs
                    else:
                        base = (96, 62, 36) if y % 2 == 0 else (72, 46, 26)  # firewood logs
                else:
                    # Flame crown along top edge
                    dist_c = abs(x - 7.5)
                    if dist_c < 4.5 - y * 0.35:
                        base = (255, 224, 88) if y >= 3 else (246, 124, 24)
                    else:
                        base = (52, 38, 30)
                px[x, y] = jitter(rng, base, 8)
    elif tile_id == 38:  # meja_tempa_atas (forging anvil plate + timber frame + ember inlay)
        for y in range(16):
            for x in range(16):
                if x in (0, 1, 14, 15) or y in (0, 1, 14, 15):
                    base = (128, 86, 48) if (x + y) % 2 == 0 else (106, 68, 38)
                elif 4 <= x <= 11 and 4 <= y <= 11:
                    if x in (7, 8) and y in (7, 8):
                        base = (224, 144, 52)  # warm bronze forge crest
                    else:
                        base = (68, 72, 78) if (x + y) % 3 != 0 else (86, 92, 98)  # anvil plate
                else:
                    base = (92, 62, 36)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 39:  # meja_tempa_samping (iron band + wooden legs + tool shelf)
        for y in range(16):
            for x in range(16):
                if y <= 2:
                    base = (74, 78, 84) if x % 3 != 0 else (98, 102, 110)  # iron rim
                elif y <= 5:
                    base = (132, 90, 52) if y != 4 else (104, 68, 38)  # timber apron
                elif x <= 2 or x >= 13:
                    base = (114, 76, 44)  # sturdy legs
                elif y in (9, 10):
                    base = (96, 64, 38)  # lower crossbeam
                else:
                    base = (56, 44, 34) if (x + y) % 4 != 0 else (76, 62, 48)  # recessed hearth
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 40:  # obor_bambu (cutout emissive torch)
        for y in range(16):
            for x in range(16):
                if 7 <= x <= 8 and 6 <= y <= 15:
                    if y == 6:
                        base = (164, 134, 82)  # twine wrap
                    elif y in (10, 14):
                        base = (146, 178, 76)  # bamboo node
                    else:
                        base = (96, 154, 56) if x == 7 else (72, 124, 44)
                    px[x, y] = jitter(rng, base, 5)
                elif 7 <= x <= 8 and y == 5:
                    px[x, y] = jitter(rng, (62, 42, 28), 6)  # charred collar
                elif (x in (6, 7, 8, 9) and y in (3, 4)) or (x in (7, 8) and y in (1, 2)):
                    if x in (7, 8) and y == 3:
                        base = (255, 240, 132)
                    elif y == 1 or x in (6, 9):
                        base = (238, 94, 24)
                    else:
                        base = (255, 168, 42)
                    px[x, y] = jitter(rng, base, 7)
                elif x == 8 and y == 0:
                    px[x, y] = jitter(rng, (250, 118, 28), 6)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 41:  # peti_kayu_depan (jati chest front + brass clasp)
        for y in range(16):
            for x in range(16):
                border = x in (0, 1, 14, 15) or y in (0, 1, 14, 15)
                if 6 <= x <= 9 and 5 <= y <= 8:
                    if x in (7, 8) and y == 7:
                        base = (58, 42, 24)  # keyhole
                    elif y == 5 or x == 6:
                        base = (242, 204, 92)  # brass highlight
                    else:
                        base = (198, 154, 54)  # brass clasp
                elif border:
                    corner = (x in (0, 1, 14, 15) and y in (0, 1, 14, 15))
                    base = (68, 70, 74) if corner else (92, 60, 34)
                elif y == 6:
                    base = (52, 34, 20)  # lid seam
                elif y % 3 == 0:
                    base = (126, 86, 48)
                else:
                    base = (158, 112, 62)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 42:  # peti_kayu_samping_atas
        for y in range(16):
            for x in range(16):
                border = x in (0, 1, 14, 15) or y in (0, 1, 14, 15)
                corner = (x in (0, 1, 14, 15) and y in (0, 1, 14, 15))
                if border:
                    base = (68, 70, 74) if corner else (92, 60, 34)
                elif y == 6:
                    base = (64, 42, 24)
                elif y % 3 == 0:
                    base = (124, 84, 46)
                else:
                    base = (156, 110, 62)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id in (43, 44):  # tungku_depan_mati / tungku_depan_nyala
        lit = (tile_id == 44)
        for y in range(16):
            for x in range(16):
                in_mouth = (4 <= x <= 11 and 9 <= y <= 13) or (5 <= x <= 10 and y == 8)
                if in_mouth:
                    if lit:
                        dist_c = abs(x - 7.5)
                        if y >= 12 and dist_c <= 2.5:
                            base = (255, 232, 108)
                        elif y >= 10 and dist_c <= 3.2:
                            base = (250, 142, 30)
                        elif y == 8 and dist_c <= 1.6:
                            base = (242, 104, 24)
                        else:
                            base = (182, 48, 18)
                    else:
                        base = (52, 46, 44) if (x + y) % 4 == 0 else (30, 28, 30)
                    px[x, y] = jitter(rng, base, 7)
                else:
                    brick_seam = (y % 4 == 0) or ((y // 4 % 2 == 0 and x in (0, 8)) or (y // 4 % 2 == 1 and x in (4, 12)))
                    if y in (6, 7) and 3 <= x <= 12:
                        base = (156, 126, 98) if (lit and y == 7) else (98, 94, 92)
                    elif lit and y in (8, 9, 10, 11, 12, 13, 14) and 3 <= x <= 12:
                        base = (138, 112, 92) if not brick_seam else (96, 76, 66)
                    elif brick_seam:
                        base = (84, 80, 78)
                    else:
                        base = (128, 124, 118) if rng.random() > 0.2 else (112, 108, 102)
                    px[x, y] = jitter(rng, base, 6)
    elif tile_id == 45:  # tungku_samping
        for y in range(16):
            for x in range(16):
                seam = (y % 4 == 0) or ((y // 4 % 2 == 0 and x in (0, 8)) or (y // 4 % 2 == 1 and x in (4, 12)))
                if seam:
                    base = (82, 78, 76)
                elif y <= 2:
                    base = (114, 110, 104)
                else:
                    base = (128, 124, 118) if rng.random() > 0.2 else (108, 104, 100)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 46:  # tungku_atas
        for y in range(16):
            for x in range(16):
                if 5 <= x <= 10 and 5 <= y <= 10:
                    base = (42, 38, 38) if (x + y) % 3 != 0 else (58, 52, 50)
                elif x in (4, 11) or y in (4, 11):
                    base = (86, 82, 78)
                elif x in (0, 15) or y in (0, 15):
                    base = (94, 90, 86)
                else:
                    base = (132, 128, 122) if (x + y) % 2 == 0 else (118, 114, 108)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 47:  # bata_tanah_liat
        for y in range(16):
            for x in range(16):
                row_b = y // 4
                off = 0 if row_b % 2 == 0 else 4
                mortar = (y % 4 == 0) or ((x + off) % 8 == 0)
                if mortar:
                    base = (192, 174, 148)
                elif y % 4 == 1:
                    base = (198, 108, 72)
                elif y % 4 == 3:
                    base = (144, 66, 44)
                else:
                    base = (176, 86, 56)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 48:  # batu_candi (carved dark andesite temple stone)
        for y in range(16):
            for x in range(16):
                if y in (0, 15) or x in (0, 15):
                    base = (52, 50, 50)
                elif y in (6, 9):
                    base = (118, 114, 108)
                elif y in (7, 8):
                    motif = (x % 4 in (1, 2))
                    base = (58, 54, 54) if motif else (98, 94, 90)
                elif y % 4 == 0 or (y < 6 and x == 8) or (y > 9 and x == 8):
                    base = (62, 58, 58)
                else:
                    base = (88, 84, 82)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 49:  # dinding_bilik (woven bamboo mat)
        for y in range(16):
            for x in range(16):
                bx = (x // 2)
                by = (y // 2)
                horiz = ((bx + by) % 2 == 0)
                if horiz:
                    if y % 2 == 1:
                        base = (146, 120, 72)
                    else:
                        base = (198, 172, 108)
                else:
                    if x % 2 == 1:
                        base = (118, 94, 54)
                    else:
                        base = (174, 148, 88)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 50:  # atap_rumbia (layered palm thatch)
        for y in range(16):
            for x in range(16):
                row_t = y % 4
                strand = (x + (y // 4) * 3) % 3
                if row_t == 3:
                    base = (92, 66, 36)
                elif row_t == 0:
                    base = (178, 142, 82) if strand != 0 else (154, 118, 64)
                else:
                    base = (156, 120, 64) if strand == 1 else (132, 98, 50)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 51:  # kaca (translucent glass frame + sheen)
        for y in range(16):
            for x in range(16):
                if x in (0, 15) or y in (0, 15):
                    px[x, y] = (206, 238, 248, 228)
                elif x in (1, 14) or y in (1, 14):
                    px[x, y] = (148, 204, 220, 156)
                elif (x + y in (6, 7)) or (x + y == 11 and 3 <= x <= 5):
                    px[x, y] = (242, 252, 255, 196)
                else:
                    px[x, y] = (176, 228, 242, 68)
    elif tile_id == 52:  # papan_kelapa (warm pale honey planks)
        for y in range(16):
            for x in range(16):
                if y % 4 == 0 or (y // 4 % 2 == 0 and x == 8) or (y // 4 % 2 == 1 and x == 0):
                    base = (128, 98, 64)
                else:
                    base = (198, 168, 118) if (y % 4 != 3) else (174, 144, 96)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 53:  # papan_akasia (rich reddish-terracotta planks)
        for y in range(16):
            for x in range(16):
                if y % 4 == 0 or (y // 4 % 2 == 0 and x == 8) or (y // 4 % 2 == 1 and x == 0):
                    base = (108, 58, 36)
                else:
                    base = (182, 108, 70) if (y % 4 != 3) else (154, 88, 54)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 54:  # semak_kering (cutout dry shrub twigs)
        twig_px = {
            (7, 15), (8, 15), (7, 14), (8, 14), (7, 13), (8, 13),
            (6, 12), (7, 12), (8, 12), (9, 12),
            (5, 11), (6, 11), (8, 11), (9, 11), (10, 11),
            (4, 10), (5, 10), (7, 10), (10, 10), (11, 10),
            (3, 9), (4, 9), (6, 9), (7, 9), (9, 9), (11, 9), (12, 9),
            (3, 8), (5, 8), (7, 8), (8, 8), (10, 8), (12, 8),
            (2, 7), (4, 7), (6, 7), (9, 7), (11, 7), (13, 7),
            (4, 6), (6, 6), (8, 6), (10, 6), (12, 6),
            (5, 5), (7, 5), (9, 5), (11, 5),
            (6, 4), (10, 4),
        }
        tuft_px = {(2, 7), (3, 8), (5, 5), (6, 4), (9, 5), (10, 4), (12, 6), (13, 7), (4, 6)}
        for y in range(16):
            for x in range(16):
                if (x, y) in tuft_px:
                    px[x, y] = jitter(rng, (176, 148, 78), 8)
                elif (x, y) in twig_px:
                    base = (92, 66, 38) if y >= 11 else (126, 94, 56)
                    px[x, y] = jitter(rng, base, 7)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 55:  # tikar_tidur_top (woven pandan cream/brown sleep mat)
        for y in range(16):
            for x in range(16):
                if x in (0, 15) or y in (0, 15):
                    base = (122, 88, 50)
                elif x in (1, 14) or y in (1, 14):
                    base = (148, 58, 44) if (x + y) % 2 == 0 else (186, 154, 96)
                elif 2 <= y <= 4 and 3 <= x <= 12:
                    base = (238, 224, 188) if y == 3 else (216, 198, 156)
                else:
                    weave = ((x // 2) + (y // 2)) % 2 == 0
                    stripe = ((x + y) % 4 == 0)
                    if weave:
                        base = (224, 200, 144) if not stripe else (196, 168, 110)
                    else:
                        base = (182, 148, 92) if not stripe else (146, 112, 66)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 56:  # tikar_tidur_side (woven pandan edge + bamboo trim)
        for y in range(16):
            for x in range(16):
                if y < 3:
                    base = (214, 188, 132) if (x + y) % 2 == 0 else (178, 146, 92)
                elif y == 3:
                    base = (148, 58, 44) if x % 2 == 0 else (184, 148, 90)
                elif y < 8:
                    base = (196, 166, 108) if ((x // 2 + y) % 2 == 0) else (154, 120, 72)
                elif y == 8:
                    base = (98, 68, 38)
                elif y < 14:
                    node = (x % 5 == 0)
                    base = (96, 124, 52) if node else ((136, 166, 74) if y % 2 == 0 else (114, 144, 60))
                else:
                    base = (118, 82, 46)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 57:  # blok_tulang (ivory bone block with vertical ribs & joint seams)
        for y in range(16):
            for x in range(16):
                if y in (0, 15) or (y in (1, 14) and x % 4 == 0):
                    base = (162, 154, 136)
                elif y in (1, 14):
                    base = (212, 206, 188)
                elif x in (3, 7, 11, 15):
                    base = (154, 146, 128) if (y % 3 != 0) else (178, 170, 152)
                elif x in (1, 5, 9, 13):
                    base = (238, 232, 214)
                else:
                    base = (216, 208, 188) if (x + y) % 5 != 0 else (196, 188, 168)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 58:  # pintu_kayu_top (wooden door top half with cutout lattice window)
        for y in range(16):
            for x in range(16):
                is_window = (3 <= x <= 12) and (3 <= y <= 13)
                is_lattice = (x in (7, 8)) or (y in (6, 10))
                if is_window and not is_lattice:
                    px[x, y] = (0, 0, 0, 0)
                elif x in (0, 15) or y == 0:
                    px[x, y] = jitter(rng, (94, 62, 34), 5)
                elif is_window and is_lattice:
                    px[x, y] = jitter(rng, (124, 86, 48), 5)
                elif x in (2, 13) or y in (2, 14):
                    px[x, y] = jitter(rng, (132, 92, 52), 5)
                else:
                    px[x, y] = jitter(rng, (164, 118, 68), 6)
    elif tile_id == 59:  # pintu_kayu_bottom (solid wooden door panel + brass latch)
        for y in range(16):
            for x in range(16):
                if (12 <= x <= 13) and (2 <= y <= 4):
                    px[x, y] = jitter(rng, (218, 178, 72), 6)
                elif x in (0, 15) or y == 15:
                    px[x, y] = jitter(rng, (94, 62, 34), 5)
                elif x in (3, 12) or y in (1, 13):
                    px[x, y] = jitter(rng, (128, 88, 48), 5)
                elif x in (4, 5, 10, 11) and 3 <= y <= 11:
                    px[x, y] = jitter(rng, (148, 104, 58), 6)
                else:
                    px[x, y] = jitter(rng, (168, 122, 72), 6)
    elif tile_id == 60:  # tangga_bambu (cutout bamboo ladder)
        for y in range(16):
            for x in range(16):
                rail = (x in (2, 3, 12, 13))
                rung = (y in (2, 3, 7, 8, 12, 13)) and (2 <= x <= 13)
                if rail or rung:
                    if rail and y % 5 == 0:
                        base = (96, 128, 48)
                    elif rung and not rail:
                        base = (156, 192, 82) if y % 5 != 3 else (122, 158, 62)
                    else:
                        base = (138, 176, 68) if x in (2, 12) else (114, 150, 56)
                    px[x, y] = jitter(rng, base, 6)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 61:  # pagar_kayu (warm wood fence post/rail grain)
        for y in range(16):
            for x in range(16):
                if x in (0, 15) or y in (0, 15):
                    base = (102, 68, 38)
                elif x in (4, 11):
                    base = (118, 80, 44)
                else:
                    base = (164, 120, 70) if (y % 4 != 0) else (142, 100, 56)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 62:  # lempeng_kayu_side (wood slab side with mid seam)
        for y in range(16):
            for x in range(16):
                if y in (0, 7, 8, 15) or (y < 8 and x == 8) or (y >= 8 and x == 0):
                    base = (116, 80, 44)
                else:
                    base = (174, 130, 76) if (y % 4 != 3) else (152, 110, 62)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 63:  # lempeng_batu_top (dressed stone slab top)
        for y in range(16):
            for x in range(16):
                if x in (0, 15) or y in (0, 15):
                    base = (114, 112, 108)
                elif x in (1, 14) or y in (1, 14):
                    base = (166, 164, 158)
                elif (x + y * 3) % 9 == 0:
                    base = (138, 136, 130)
                else:
                    base = (152, 150, 144)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 64:  # lempeng_batu_side (stone slab side with horizontal mid seam)
        for y in range(16):
            for x in range(16):
                if y in (0, 7, 8, 15):
                    base = (108, 106, 102)
                elif y in (1, 9):
                    base = (168, 166, 160)
                elif (y < 8 and x == 8) or (y >= 8 and x == 0):
                    base = (118, 116, 112)
                else:
                    base = (146, 144, 138)
                px[x, y] = jitter(rng, base, 5)
    elif tile_id == 65:  # tangga_blok (dressed stone block for stairs)
        for y in range(16):
            for x in range(16):
                seam = (y in (0, 8)) or (y < 8 and x == 8) or (y >= 8 and x == 0)
                if seam:
                    base = (98, 96, 92)
                elif y in (1, 9):
                    base = (158, 156, 148)
                else:
                    base = (134, 132, 126) if (x + y) % 5 != 0 else (120, 118, 112)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 66:  # tanah_garapan (dry tilled soil furrows)
        for y in range(16):
            for x in range(16):
                if y % 4 == 0:
                    base = (86, 56, 34)
                elif y % 4 == 2:
                    base = (134, 94, 58)
                else:
                    base = (114, 78, 48)
                px[x, y] = jitter(rng, base, 7)
    elif tile_id == 67:  # tanah_garapan_basah (moist dark tilled soil furrows)
        for y in range(16):
            for x in range(16):
                if y % 4 == 0:
                    base = (42, 26, 16)
                elif y % 4 == 2:
                    base = (76, 48, 28)
                else:
                    base = (60, 38, 22)
                px[x, y] = jitter(rng, base, 6)
    elif tile_id == 68:  # padi_1 (young rice shoots, cutout)
        shoots = {
            (4, 15), (4, 14), (4, 13), (3, 12),
            (8, 15), (8, 14), (8, 13), (8, 12), (9, 11),
            (12, 15), (12, 14), (11, 13),
        }
        for y in range(16):
            for x in range(16):
                if (x, y) in shoots:
                    base = (96, 178, 64) if y <= 12 else (68, 136, 46)
                    px[x, y] = jitter(rng, base, 7)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 69:  # padi_2 (mid-growth rice stalks, cutout)
        stalks = {
            (3, 15), (3, 14), (3, 13), (3, 12), (3, 11), (2, 10), (2, 9), (4, 10),
            (7, 15), (7, 14), (7, 13), (7, 12), (7, 11), (7, 10), (7, 9), (6, 8), (8, 8), (8, 7),
            (12, 15), (12, 14), (12, 13), (12, 12), (12, 11), (11, 10), (13, 9), (13, 8),
        }
        tips = {(2, 9), (6, 8), (8, 7), (13, 8)}
        for y in range(16):
            for x in range(16):
                if (x, y) in tips:
                    px[x, y] = jitter(rng, (164, 198, 74), 7)
                elif (x, y) in stalks:
                    base = (86, 164, 58) if y < 12 else (62, 128, 44)
                    px[x, y] = jitter(rng, base, 7)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 70:  # padi_3 (ripe golden rice crop, cutout)
        stems = {
            (3, 15), (3, 14), (3, 13), (3, 12), (3, 11), (3, 10), (3, 9), (3, 8),
            (7, 15), (7, 14), (7, 13), (7, 12), (7, 11), (7, 10), (7, 9), (7, 8), (7, 7),
            (12, 15), (12, 14), (12, 13), (12, 12), (12, 11), (12, 10), (12, 9), (12, 8),
        }
        heads = {
            (2, 7), (3, 6), (3, 7), (4, 5), (4, 6), (4, 7), (5, 7),
            (6, 5), (6, 6), (7, 4), (7, 5), (7, 6), (8, 4), (8, 5), (8, 6), (9, 6),
            (11, 6), (11, 7), (12, 5), (12, 6), (12, 7), (13, 6), (13, 7), (14, 7),
        }
        for y in range(16):
            for x in range(16):
                if (x, y) in heads:
                    base = (242, 206, 74) if y <= 5 else (212, 164, 52)
                    px[x, y] = jitter(rng, base, 8)
                elif (x, y) in stems:
                    base = (146, 152, 58) if y < 11 else (86, 124, 46)
                    px[x, y] = jitter(rng, base, 6)
                else:
                    px[x, y] = (0, 0, 0, 0)
    elif tile_id == 71:  # bibit_pohon (tropical tree sapling, cutout)
        trunk = {(7, 15), (8, 15), (7, 14), (8, 14), (7, 13), (8, 13), (7, 12), (8, 12), (7, 11), (8, 11)}
        crown = {
            (6, 4), (7, 4), (8, 4), (9, 4),
            (5, 5), (6, 5), (7, 5), (8, 5), (9, 5), (10, 5),
            (4, 6), (5, 6), (6, 6), (7, 6), (8, 6), (9, 6), (10, 6), (11, 6),
            (4, 7), (5, 7), (6, 7), (7, 7), (8, 7), (9, 7), (10, 7), (11, 7),
            (5, 8), (6, 8), (7, 8), (8, 8), (9, 8), (10, 8),
            (5, 9), (6, 9), (7, 9), (8, 9), (9, 9), (10, 9),
            (6, 10), (7, 10), (8, 10), (9, 10),
        }
        for y in range(16):
            for x in range(16):
                if (x, y) in trunk:
                    px[x, y] = jitter(rng, (112, 74, 44), 6)
                elif (x, y) in crown:
                    base = (92, 174, 62) if (y <= 6 or (x + y) % 3 == 0) else (56, 128, 46)
                    px[x, y] = jitter(rng, base, 7)
                else:
                    px[x, y] = (0, 0, 0, 0)
    return img


def blit_padded(atlas: Image.Image, tile_id: int, tile: Image.Image) -> None:
    col = tile_id % GRID_COLS
    row = tile_id // GRID_COLS
    sx = col * SLOT_SIZE
    sy = row * SLOT_SIZE

    atlas.paste(tile, (sx + TILE_PAD, sy + TILE_PAD))
    apx = atlas.load()
    tpx = tile.load()

    for i in range(TILE_INNER):
        apx[sx + TILE_PAD + i, sy] = tpx[i, 0]
        apx[sx + TILE_PAD + i, sy + SLOT_SIZE - 1] = tpx[i, TILE_INNER - 1]
        apx[sx, sy + TILE_PAD + i] = tpx[0, i]
        apx[sx + SLOT_SIZE - 1, sy + TILE_PAD + i] = tpx[TILE_INNER - 1, i]

    apx[sx, sy] = tpx[0, 0]
    apx[sx + SLOT_SIZE - 1, sy] = tpx[TILE_INNER - 1, 0]
    apx[sx, sy + SLOT_SIZE - 1] = tpx[0, TILE_INNER - 1]
    apx[sx + SLOT_SIZE - 1, sy + SLOT_SIZE - 1] = tpx[TILE_INNER - 1, TILE_INNER - 1]


def verify_atlas(path: Path) -> None:
    assert len(ALL_TILES) == 72, f"Expected 72 tiles, got {len(ALL_TILES)}"
    img = Image.open(path)
    assert img.size == (ATLAS_W, ATLAS_H), f"Expected {(ATLAS_W, ATLAS_H)}, got {img.size}"
    assert img.mode == "RGBA", f"Expected RGBA, got {img.mode}"
    px = img.load()

    for tid in ALL_TILES:
        col = tid % GRID_COLS
        row = tid // GRID_COLS
        sx = col * SLOT_SIZE
        sy = row * SLOT_SIZE

        non_zero = 0
        for y in range(TILE_INNER):
            for x in range(TILE_INNER):
                _r, _g, _b, a = px[sx + 1 + x, sy + 1 + y]
                if a > 0:
                    non_zero += 1
                if tid in OPAQUE_TILES:
                    assert a == 255, f"Tile {tid} opaque pixel ({x},{y}) has alpha {a}"
        assert non_zero > 0, f"Tile {tid} is completely transparent"

        for i in range(TILE_INNER):
            assert px[sx + 1 + i, sy] == px[sx + 1 + i, sy + 1], f"Top pad mismatch tile {tid}"
            assert px[sx + 1 + i, sy + 17] == px[sx + 1 + i, sy + 16], f"Bottom pad mismatch tile {tid}"
            assert px[sx, sy + 1 + i] == px[sx + 1, sy + 1 + i], f"Left pad mismatch tile {tid}"
            assert px[sx + 17, sy + 1 + i] == px[sx + 16, sy + 1 + i], f"Right pad mismatch tile {tid}"
        assert px[sx, sy] == px[sx + 1, sy + 1], f"TL corner mismatch tile {tid}"
        assert px[sx + 17, sy] == px[sx + 16, sy + 1], f"TR corner mismatch tile {tid}"
        assert px[sx, sy + 17] == px[sx + 1, sy + 16], f"BL corner mismatch tile {tid}"
        assert px[sx + 17, sy + 17] == px[sx + 16, sy + 16], f"BR corner mismatch tile {tid}"


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--self-check", action="store_true")
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    out_path = repo_root / "assets" / "textures" / "atlas_padded.png"
    out_path.parent.mkdir(parents=True, exist_ok=True)

    atlas = Image.new("RGBA", (ATLAS_W, ATLAS_H), (0, 0, 0, 0))
    for tid in ALL_TILES:
        blit_padded(atlas, tid, make_tile(tid))

    tmp_path = out_path.with_suffix(".png.tmp")
    atlas.save(tmp_path, format="PNG")
    os.replace(tmp_path, out_path)

    if args.self_check:
        verify_atlas(out_path)
        print(f"OK: {out_path.name} ({ATLAS_W}x{ATLAS_H}, {len(ALL_TILES)} tiles verified)")
    else:
        print(f"Generated {out_path}")


if __name__ == "__main__":
    main()
